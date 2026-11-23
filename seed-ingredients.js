const localStore = require('./local-store');

const userId = 1;
const seedItems = [
  ['우유', 'FRIDGE', 5],
  ['계란', 'FRIDGE', 20],
  ['두부', 'FRIDGE', 7],
  ['대파', 'FRIDGE', 10],
  ['양배추', 'FRIDGE', 18],
  ['오이', 'FRIDGE', 6],
  ['토마토', 'FRIDGE', 8],
  ['양송이버섯', 'FRIDGE', 5],
  ['브로콜리', 'FRIDGE', 9],
  ['파프리카', 'FRIDGE', 12],
  ['슬라이스 치즈', 'FRIDGE', 25],
  ['플레인 요거트', 'FRIDGE', 14],
  ['버터', 'FRIDGE', 45],
  ['생크림', 'FRIDGE', 6],
  ['숙주', 'FRIDGE', 4],
  ['연어', 'FREEZER', 120],
  ['소고기', 'FREEZER', 150],
  ['돼지고기', 'FREEZER', 140],
  ['오징어', 'FREEZER', 180],
  ['냉동 완두콩', 'FREEZER', 200],
  ['냉동 옥수수', 'FREEZER', 190],
  ['떡', 'FREEZER', 90],
  ['베이컨', 'FREEZER', 100],
  ['쌀', 'ROOM', 365],
  ['양파', 'ROOM', 30],
  ['마늘', 'ROOM', 45],
  ['사과', 'ROOM', 20],
  ['귤', 'ROOM', 15],
  ['올리브유', 'ROOM', 300],
  ['파스타면', 'ROOM', 365],
];

function dateAfter(days) {
  const date = new Date();
  date.setHours(12, 0, 0, 0);
  date.setDate(date.getDate() + days);
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

async function main() {
  const existing = await localStore.listIngredients(userId);
  const existingNames = new Set(existing.map((item) => item.name));
  let added = 0;

  for (const [name, storageType, daysUntilExpiration] of seedItems) {
    if (existingNames.has(name)) continue;
    await localStore.addIngredient({
      userId,
      name,
      storageType,
      expireDate: dateAfter(daysUntilExpiration),
    });
    existingNames.add(name);
    added += 1;
  }

  console.log(`Added ${added} sample ingredients for user ${userId}.`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
