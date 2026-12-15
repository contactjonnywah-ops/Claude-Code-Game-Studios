// Soul-credit upgrades between contracts (design/game-brief.md, "Scoring and rewards").
// Pure, tested in tests/unit/upgrades.test.ts. data/upgrades.json holds the numbers.

export interface UpgradeDef {
  id: string; name: string; text: string; prices: number[]; costCut?: number; rangeBonus?: number; energyBonus?: number;
  /** An ability this upgrade makes usable at any tier (the big powers, bought with soul credits). */
  unlocks?: string;
}
export interface OutfitDef { id: string; name: string; price: number; color: string; glow: string }
export interface Upgrades { upgrades: UpgradeDef[]; outfits: OutfitDef[] }

/** What the player owns: credits, a level per upgrade, outfits bought and the one worn. */
export interface Wallet { credits: number; levels: Record<string, number>; outfits: string[]; wearing: string }

export const newWallet = (credits = 0): Wallet => ({ credits, levels: {}, outfits: ['sheet'], wearing: 'sheet' });

/** The next level's price, or null once an upgrade is maxed. */
export function priceOf(def: UpgradeDef, w: Wallet): number | null {
  return def.prices[w.levels[def.id] ?? 0] ?? null;
}

/** Buys the next level of an upgrade or an outfit; returns the new wallet, or null if it can't. */
export function buy(data: Upgrades, w: Wallet, id: string): Wallet | null {
  const up = data.upgrades.find(u => u.id === id);
  if (up) {
    const price = priceOf(up, w);
    if (price === null || price > w.credits) return null;
    return { ...w, credits: w.credits - price, levels: { ...w.levels, [id]: (w.levels[id] ?? 0) + 1 } };
  }
  const fit = data.outfits.find(o => o.id === id);
  if (!fit || w.outfits.includes(id) || fit.price > w.credits) return null;
  return { ...w, credits: w.credits - fit.price, outfits: [...w.outfits, id], wearing: id };
}

/** What the owned upgrades do in a round: an energy-cost multiplier, extra range, start energy, and abilities freed from their tier. */
export function effectsOf(data: Upgrades, w: Wallet): { costMult: number; rangeBonus: number; energyBonus: number; unlocked: string[] } {
  let costMult = 1, rangeBonus = 0, energyBonus = 0;
  const unlocked: string[] = [];
  for (const u of data.upgrades) {
    const n = w.levels[u.id] ?? 0;
    costMult -= (u.costCut ?? 0) * n;
    rangeBonus += (u.rangeBonus ?? 0) * n;
    energyBonus += (u.energyBonus ?? 0) * n;
    if (u.unlocks && n > 0) unlocked.push(u.unlocks);
  }
  return { costMult: Math.max(0.1, costMult), rangeBonus, energyBonus, unlocked };
}
