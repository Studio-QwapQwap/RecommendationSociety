import type { SectorGroup, SectorPack } from '../types.ts';
import { KITCHEN_SECTOR_PACKS } from './kitchenPacks.ts';
import { RETAIL_SECTOR_PACKS } from './retailPacks.ts';
import { SPACE_SECTOR_PACKS } from './spacePacks.ts';

export const ALL_SECTOR_PACKS: SectorPack[] = [
  ...KITCHEN_SECTOR_PACKS,
  ...RETAIL_SECTOR_PACKS,
  ...SPACE_SECTOR_PACKS,
];

export const SECTOR_PACK_MAP: Record<string, SectorPack> = Object.fromEntries(
  ALL_SECTOR_PACKS.map((p) => [p.id, p]),
);

export function getSectorPackById(id: string): SectorPack {
  const pack = SECTOR_PACK_MAP[id];
  if (!pack) {
    throw new Error(`Unknown SectorPack id: ${id}`);
  }
  return pack;
}

export function getSectorPacksByGroup(group: SectorGroup): SectorPack[] {
  return ALL_SECTOR_PACKS.filter((p) => p.group === group);
}
