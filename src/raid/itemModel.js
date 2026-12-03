// The 3D model for any item you can find on a raid (cable, electronics or valuable).
import { ITEMS } from '../data/items.js';
import { createCableModel } from './cableModels.js';
import { createElectronicsModel } from './electronicsModels.js';
import { createValuableModel } from './valuableModel.js';

export function createItemModel(itemId) {
  const kind = ITEMS[itemId].kind;
  if (kind === 'cable') return createCableModel(itemId);
  if (kind === 'electronics') return createElectronicsModel(itemId);
  return createValuableModel(itemId);
}
