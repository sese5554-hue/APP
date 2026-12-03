const fs = require('fs/promises');
const path = require('path');

const dataDirectory = path.join(__dirname, 'data');
const dataFile = path.join(dataDirectory, 'local-store.json');
let pendingWrite = Promise.resolve();

function emptyStore() {
  return { nextIngredientId: -1, nextUserId: 1, ingredients: [], users: [], sessions: [] };
}

async function readFromDisk() {
  try {
    const parsed = JSON.parse(await fs.readFile(dataFile, 'utf8'));
    if (!Array.isArray(parsed.ingredients)) return emptyStore();
    return {
      nextIngredientId: Number(parsed.nextIngredientId) || -1,
      nextUserId: Number(parsed.nextUserId) || 1,
      ingredients: parsed.ingredients,
      users: Array.isArray(parsed.users) ? parsed.users : [],
      sessions: Array.isArray(parsed.sessions) ? parsed.sessions : [],
    };
  } catch (error) {
    if (error.code === 'ENOENT') return emptyStore();
    throw error;
  }
}

async function findUserByEmail(email) {
  const store = await readStore();
  return store.users.find((user) => user.email === email.toLowerCase()) || null;
}

function addUser({ email, nickname, passwordSalt, passwordHash }) {
  return updateStore((store) => {
    const normalizedEmail = email.toLowerCase();
    if (store.users.some((user) => user.email === normalizedEmail)) return null;
    const user = {
      id: store.nextUserId++,
      email: normalizedEmail,
      nickname: nickname.trim(),
      passwordSalt,
      passwordHash,
      createdAt: new Date().toISOString(),
    };
    store.users.push(user);
    return { id: user.id, email: user.email, nickname: user.nickname };
  });
}

function addSession(tokenHash, userId, expiresAt) {
  return updateStore((store) => {
    store.sessions = store.sessions.filter((session) => session.expiresAt > Date.now());
    store.sessions.push({ tokenHash, userId, expiresAt });
  });
}

async function findSession(tokenHash) {
  const store = await readStore();
  const session = store.sessions.find(
    (item) => item.tokenHash === tokenHash && item.expiresAt > Date.now(),
  );
  if (!session) return null;
  const user = store.users.find((item) => item.id === session.userId);
  return user ? { id: user.id, email: user.email, nickname: user.nickname } : null;
}

function removeSession(tokenHash) {
  return updateStore((store) => {
    store.sessions = store.sessions.filter((session) => session.tokenHash !== tokenHash);
  });
}

async function readStore() {
  await pendingWrite;
  return readFromDisk();
}

function updateStore(update) {
  const write = pendingWrite.then(async () => {
    const store = await readFromDisk();
    const result = update(store);
    await fs.mkdir(dataDirectory, { recursive: true });
    const temporaryFile = `${dataFile}.tmp`;
    await fs.writeFile(temporaryFile, JSON.stringify(store, null, 2), 'utf8');
    await fs.rename(temporaryFile, dataFile);
    return result;
  });
  pendingWrite = write.catch(() => {});
  return write;
}

async function listIngredients(userId, storageType) {
  const store = await readStore();
  return store.ingredients
    .filter((item) => item.user_id === Number(userId) && !item.is_consumed)
    .filter((item) => !storageType || item.storage_type === storageType)
    .sort((a, b) => a.expire_date.localeCompare(b.expire_date))
    .map((item) => ({ ...item }));
}

async function listHistory(userId) {
  const store = await readStore();
  return store.ingredients
    .filter((item) => item.user_id === Number(userId) && Boolean(item.is_consumed))
    .sort((a, b) => String(b.consumed_at || '').localeCompare(String(a.consumed_at || '')))
    .map((item) => ({ ...item }));
}

function addIngredient({ userId, name, storageType, expireDate }) {
  return updateStore((store) => {
    const ingredient = {
      ingredient_id: store.nextIngredientId--,
      user_id: Number(userId),
      name: name.trim(),
      storage_type: storageType,
      expire_date: expireDate,
      is_consumed: 0,
      created_at: new Date().toISOString().slice(0, 19).replace('T', ' '),
    };
    store.ingredients.push(ingredient);
    return { ...ingredient };
  });
}

function deleteIngredient(id, userId) {
  return updateStore((store) => {
    const previousLength = store.ingredients.length;
    store.ingredients = store.ingredients.filter(
      (item) => item.ingredient_id !== Number(id) || item.user_id !== Number(userId),
    );
    return store.ingredients.length !== previousLength;
  });
}

function updateIngredient(id, userId, { name, storageType, expireDate }) {
  return updateStore((store) => {
    const ingredient = store.ingredients.find(
      (item) => item.ingredient_id === Number(id) && item.user_id === Number(userId) && !item.is_consumed,
    );
    if (!ingredient) return null;
    ingredient.name = name.trim();
    ingredient.storage_type = storageType;
    ingredient.expire_date = expireDate;
    return { ...ingredient };
  });
}

function consumeIngredient(id, userId) {
  return updateStore((store) => {
    const ingredient = store.ingredients.find(
      (item) => item.ingredient_id === Number(id) && item.user_id === Number(userId),
    );
    if (!ingredient) return null;
    ingredient.is_consumed = 1;
    ingredient.consumed_at = new Date().toISOString();
    return ingredient.name;
  });
}

async function recommendRecipes(ingredient) {
  const name = ingredient || '식재료';
  return [
    {
      title: `${name} 간단 볶음`,
      ingredients: `${name}, 식용유, 소금`,
      instructions: `1. ${name}을 먹기 좋게 손질합니다.\n2. 팬에 기름을 두르고 재료를 볶습니다.\n3. 소금으로 간을 맞춰 완성합니다.`,
      imageUrl: null,
      isFallback: true,
    },
    {
      title: `${name} 달걀 요리`,
      ingredients: `${name}, 달걀 2개, 소금`,
      instructions: `1. ${name}을 작게 썹니다.\n2. 달걀을 풀어 재료와 함께 익힙니다.\n3. 속까지 익으면 완성합니다.`,
      imageUrl: null,
      isFallback: true,
    },
  ];
}

module.exports = {
  findUserByEmail,
  addUser,
  addSession,
  findSession,
  removeSession,
  listIngredients,
  listHistory,
  addIngredient,
  updateIngredient,
  deleteIngredient,
  consumeIngredient,
  recommendRecipes,
};
