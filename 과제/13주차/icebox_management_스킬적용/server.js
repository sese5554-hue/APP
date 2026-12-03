require('dotenv').config();
const express = require('express');
const cors = require('cors');
const axios = require('axios');
const crypto = require('crypto');
const { promisify } = require('util');
const path = require('path');
const pool = require('./db');
const localStore = require('./local-store');

const app = express();
const scrypt = promisify(crypto.scrypt);
app.use(cors());
app.use(express.json());
app.use(express.static(path.join(__dirname, 'web')));
app.use(
  '/vendor/zxing',
  express.static(path.join(__dirname, 'node_modules/@zxing/browser/umd')),
);

function dDay(value) {
  const [y, m, d] = String(value).slice(0, 10).split('-').map(Number);
  const expiry = Date.UTC(y, m - 1, d);
  const now = new Date();
  const today = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
  return Math.round((expiry - today) / 86400000);
}

const storageTypes = ['FRIDGE', 'FREEZER', 'ROOM'];
const localFallbackCodes = new Set([
  'ECONNREFUSED',
  'ETIMEDOUT',
  'ENOTFOUND',
  'PROTOCOL_CONNECTION_LOST',
  'ER_BAD_DB_ERROR',
  'ER_NO_SUCH_TABLE',
  'ER_ACCESS_DENIED_ERROR',
]);

function canUseLocalStore(error) {
  const unavailable = localFallbackCodes.has(error.code);
  if (unavailable && !canUseLocalStore.warned) {
    console.warn('MariaDB is unavailable; saving app data in data/local-store.json.');
    canUseLocalStore.warned = true;
  }
  return unavailable;
}

function hashToken(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

async function issueSession(user) {
  const token = crypto.randomBytes(32).toString('hex');
  const expiresAt = Date.now() + 30 * 24 * 60 * 60 * 1000;
  await localStore.addSession(hashToken(token), user.id, expiresAt);
  return { token, user: { id: user.id, email: user.email, nickname: user.nickname } };
}

async function requireAuth(req, res, next) {
  const value = req.get('authorization') || '';
  const token = value.startsWith('Bearer ') ? value.slice(7) : '';
  if (!token) return res.status(401).json({ error: 'Please sign in to continue.' });
  try {
    const user = await localStore.findSession(hashToken(token));
    if (!user) return res.status(401).json({ error: 'Your session expired. Please sign in again.' });
    req.user = user;
    return next();
  } catch (error) {
    return next(error);
  }
}

app.get('/api/health', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    return res.json({ status: 'ok', storage: 'mariadb', apiVersion: 'history-v1' });
  } catch (error) {
    if (canUseLocalStore(error)) {
      return res.json({ status: 'ok', storage: 'local-json', apiVersion: 'history-v1' });
    }
    return res.status(503).json({ status: 'error' });
  }
});

app.post('/api/auth/signup', async (req, res) => {
  const { email, nickname, password } = req.body || {};
  const normalizedEmail = typeof email === 'string' ? email.trim().toLowerCase() : '';
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)) return res.status(400).json({ error: 'Enter a valid email address.' });
  if (typeof nickname !== 'string' || !nickname.trim() || nickname.trim().length > 30) return res.status(400).json({ error: 'Name must be between 1 and 30 characters.' });
  if (typeof password !== 'string' || password.length < 8) return res.status(400).json({ error: 'Password must be at least 8 characters.' });
  try {
    const passwordSalt = crypto.randomBytes(16).toString('hex');
    const passwordHash = (await scrypt(password, passwordSalt, 64)).toString('hex');
    const user = await localStore.addUser({ email: normalizedEmail, nickname, passwordSalt, passwordHash });
    if (!user) return res.status(409).json({ error: 'An account with this email already exists.' });
    return res.status(201).json(await issueSession(user));
  } catch (error) {
    console.error(error);
    return res.status(500).json({ error: 'Could not create your account.' });
  }
});

app.post('/api/auth/login', async (req, res) => {
  const email = typeof req.body?.email === 'string' ? req.body.email.trim().toLowerCase() : '';
  const password = typeof req.body?.password === 'string' ? req.body.password : '';
  try {
    const user = await localStore.findUserByEmail(email);
    if (!user || !password) return res.status(401).json({ error: 'Email or password is incorrect.' });
    const passwordHash = (await scrypt(password, user.passwordSalt, 64)).toString('hex');
    const expected = Buffer.from(user.passwordHash, 'hex');
    const actual = Buffer.from(passwordHash, 'hex');
    if (expected.length !== actual.length || !crypto.timingSafeEqual(expected, actual)) {
      return res.status(401).json({ error: 'Email or password is incorrect.' });
    }
    return res.json(await issueSession(user));
  } catch (error) {
    console.error(error);
    return res.status(500).json({ error: 'Could not sign in.' });
  }
});

app.get('/api/auth/me', requireAuth, (req, res) => res.json({ user: req.user }));
app.post('/api/auth/logout', requireAuth, async (req, res) => {
  const token = req.get('authorization').slice(7);
  await localStore.removeSession(hashToken(token));
  return res.json({ loggedOut: true });
});

app.use('/api/ingredients', requireAuth);
app.use('/api/recipes', requireAuth);

app.get('/api/products/barcode/:barcode', requireAuth, async (req, res) => {
  const { barcode } = req.params;
  if (!/^\d{8,14}$/.test(barcode)) {
    return res.status(400).json({ error: 'Invalid barcode.' });
  }

  try {
    const response = await axios.get(
      `https://world.openfoodfacts.org/api/v2/product/${barcode}.json`,
      {
        params: {
          fields: 'status,product_name_ko,product_name,product_name_en',
        },
        headers: {
          'User-Agent': 'CleanPlateToday/1.0 (https://github.com/sese5554-hue/APP)',
        },
        timeout: 5000,
      },
    );
    const product = response.data?.status === 1 ? response.data.product : null;
    const name = [
      product?.product_name_ko,
      product?.product_name,
      product?.product_name_en,
    ].find((value) => typeof value === 'string' && value.trim());

    if (!name) return res.status(404).json({ error: '상품을 찾을 수 없습니다.' });
    return res.json({ barcode, name: name.trim() });
  } catch (error) {
    console.error('Barcode product lookup failed:', error.message);
    return res.status(502).json({ error: '상품 정보를 조회할 수 없습니다.' });
  }
});

app.post('/api/ingredients', async (req, res) => {
  const { name, storageType, expireDate } = req.body || {};
  if (typeof name !== 'string' || !name.trim()) return res.status(400).json({ error: 'Ingredient name is required.' });
  if (!storageTypes.includes(storageType)) return res.status(400).json({ error: 'Invalid storage type.' });
  if (typeof expireDate !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(expireDate) || Number.isNaN(Date.parse(expireDate + 'T00:00:00Z'))) return res.status(400).json({ error: 'Expiration date must use YYYY-MM-DD.' });
  try {
    const ingredient = await localStore.addIngredient({ userId: req.user.id, name, storageType, expireDate });
    return res.status(201).json({ ...ingredient, dDay: dDay(ingredient.expire_date) });
  } catch (error) {
    console.error(error);
    return res.status(500).json({ error: 'Could not add ingredient.' });
  }
});

app.put('/api/ingredients/:id', async (req, res) => {
  const id = Number(req.params.id);
  const { name, storageType, expireDate } = req.body || {};
  if (!Number.isInteger(id) || id === 0) return res.status(400).json({ error: 'Invalid ingredient id.' });
  if (typeof name !== 'string' || !name.trim()) return res.status(400).json({ error: 'Ingredient name is required.' });
  if (!storageTypes.includes(storageType)) return res.status(400).json({ error: 'Invalid storage type.' });
  if (typeof expireDate !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(expireDate) || Number.isNaN(Date.parse(`${expireDate}T00:00:00Z`))) return res.status(400).json({ error: 'Expiration date must use YYYY-MM-DD.' });

  try {
    if (id < 0) {
      const ingredient = await localStore.updateIngredient(id, req.user.id, { name, storageType, expireDate });
      if (!ingredient) return res.status(404).json({ error: 'Ingredient not found.' });
      return res.json({ ...ingredient, dDay: dDay(ingredient.expire_date) });
    }
    const [existing] = await pool.execute(
      'SELECT ingredient_id FROM ingredients WHERE ingredient_id=? AND is_consumed=FALSE',
      [id],
    );
    if (!existing.length) return res.status(404).json({ error: 'Ingredient not found.' });
    await pool.execute(
      'UPDATE ingredients SET name=?, storage_type=?, expire_date=? WHERE ingredient_id=?',
      [name.trim(), storageType, expireDate, id],
    );
    const [rows] = await pool.execute(
      'SELECT ingredient_id,user_id,name,storage_type,expire_date,is_consumed,created_at FROM ingredients WHERE ingredient_id=?',
      [id],
    );
    return res.json({ ...rows[0], dDay: dDay(rows[0].expire_date) });
  } catch (error) {
    if (canUseLocalStore(error)) {
      const ingredient = await localStore.updateIngredient(id, req.user.id, { name, storageType, expireDate });
      if (!ingredient) return res.status(404).json({ error: 'Ingredient not found.' });
      return res.json({ ...ingredient, dDay: dDay(ingredient.expire_date) });
    }
    console.error(error);
    return res.status(500).json({ error: 'Could not update ingredient.' });
  }
});

app.get('/api/ingredients/history', async (req, res) => {
  try {
    const rows = await localStore.listHistory(req.user.id);
    return res.json(rows.map((row) => ({ ...row, dDay: dDay(row.expire_date) })));
  } catch (error) {
    console.error(error);
    return res.status(500).json({ error: 'Could not load consumed ingredient history.' });
  }
});

app.get('/api/ingredients', async (req, res) => {
  const { storageType } = req.query;
  if (storageType !== undefined && !storageTypes.includes(storageType)) return res.status(400).json({ error: 'Invalid storage type.' });
  try {
    const rows = await localStore.listIngredients(req.user.id, storageType);
    return res.json(rows.map((row) => ({ ...row, dDay: dDay(row.expire_date) })));
  } catch (error) {
    console.error(error);
    return res.status(500).json({ error: 'Could not load ingredients.' });
  }
});

app.patch('/api/ingredients/:id/consume', async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id === 0) return res.status(400).json({ error: '유효한 식재료 id가 필요합니다.' });
  if (id < 0) {
    const name = await localStore.consumeIngredient(id, req.user.id);
    if (name === null) return res.status(404).json({ error: 'Ingredient not found.' });
    return res.json({ isConsumed: true, repurchaseUrl: `https://www.coupang.com/np/search?q=${encodeURIComponent(name)}` });
  }
  try {
    const [rows] = await pool.execute('SELECT name FROM ingredients WHERE ingredient_id=?', [id]);
    if (!rows.length) return res.status(404).json({ error: '식재료를 찾을 수 없습니다.' });
    await pool.execute('UPDATE ingredients SET is_consumed=TRUE WHERE ingredient_id=?', [id]);
    return res.json({ isConsumed: true, repurchaseUrl: `https://www.coupang.com/np/search?q=${encodeURIComponent(rows[0].name)}` });
  } catch (error) {
    if (canUseLocalStore(error)) {
      const name = await localStore.consumeIngredient(id, req.user.id);
      if (name === null) return res.status(404).json({ error: 'Ingredient not found.' });
      return res.json({ isConsumed: true, repurchaseUrl: `https://www.coupang.com/np/search?q=${encodeURIComponent(name)}` });
    }
    console.error(error);
    return res.status(500).json({ error: 'Could not consume ingredient.' });
  }
});

app.delete('/api/ingredients/:id', async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id === 0) return res.status(400).json({ error: '유효한 식재료 id가 필요합니다.' });
  if (id < 0) {
    const deleted = await localStore.deleteIngredient(id, req.user.id);
    if (!deleted) return res.status(404).json({ error: 'Ingredient not found.' });
    return res.json({ deleted: true });
  }
  try {
    const [result] = await pool.execute('DELETE FROM ingredients WHERE ingredient_id=?', [id]);
    if (!result.affectedRows) return res.status(404).json({ error: '식재료를 찾을 수 없습니다.' });
    return res.json({ deleted: true });
  } catch (error) {
    if (canUseLocalStore(error)) {
      const deleted = await localStore.deleteIngredient(id, req.user.id);
      if (!deleted) return res.status(404).json({ error: 'Ingredient not found.' });
      return res.json({ deleted: true });
    }
    console.error(error);
    return res.status(500).json({ error: 'Could not delete ingredient.' });
  }
});

async function fallbackRecipes(ingredient) {
  try {
    let [rows] = ingredient ? await pool.execute('SELECT title,ingredients_text,instructions,image_url FROM seed_recipes WHERE keyword LIKE ? ORDER BY recipe_id', [`%${ingredient}%`]) : [[]];
    if (!rows.length) [rows] = await pool.query('SELECT title,ingredients_text,instructions,image_url FROM seed_recipes ORDER BY RAND() LIMIT 3');
    return rows.map(row => ({ title: row.title, ingredients: row.ingredients_text, instructions: row.instructions, imageUrl: row.image_url, isFallback: true }));
  } catch (error) {
    if (canUseLocalStore(error)) return localStore.recommendRecipes(ingredient);
    throw error;
  }
}

function mapMfdsRecipe(row) {
  const instructions = [];
  for (let i = 1; i <= 20; i += 1) {
    const value = row[`MANUAL${String(i).padStart(2, '0')}`];
    if (typeof value === 'string' && value.trim()) instructions.push(value.trim());
  }
  return { title: row.RCP_NM || '', ingredients: row.RCP_PARTS_DTLS || '', instructions: instructions.join('\n'), imageUrl: row.ATT_FILE_NO_MAIN || null, isFallback: false };
}

app.get('/api/recipes/recommend', async (req, res) => {
  const ingredient = typeof req.query.ingredient === 'string' ? req.query.ingredient.trim() : '';
  if (!ingredient) return res.status(400).json({ error: 'ingredient query가 필요합니다.' });
  try {
    if (process.env.MFDS_API_KEY) {
      const url = `http://openapi.foodsafetykorea.go.kr/api/${encodeURIComponent(process.env.MFDS_API_KEY)}/COOKRCP01/json/1/5/RCP_PARTS_DTLS=${encodeURIComponent(ingredient)}`;
      const response = await axios.get(url, { timeout: 2000 });
      const rows = response.data?.COOKRCP01?.row;
      if (Array.isArray(rows) && rows.length) return res.json(rows.map(mapMfdsRecipe));
    }
    return res.json(await fallbackRecipes(ingredient));
  } catch (error) {
    try { return res.json(await fallbackRecipes(ingredient)); }
    catch (fallbackError) { console.error(fallbackError); return res.status(500).json({ error: '레시피를 조회하지 못했습니다.' }); }
  }
});

app.use((error, req, res, next) => {
  console.error(error);
  return res.status(500).json({ error: '서버 내부 오류가 발생했습니다.' });
});

const port = Number(process.env.PORT || 3000);
app.listen(port, () => console.log(`API listening on http://localhost:${port}`));
