import { describe, expect, it } from 'vitest';
import {
  DESIGN_LIBRARY,
  DETAIL_META,
  FINISH_META,
  LENGTH_META,
  OCCASION_META,
  PALETTE_META,
  SHAPE_META,
  getDesignById,
  recommend,
  suggestedServiceFor,
} from './recommendation';
import type { DetailKey, FinishKey, LengthKey, OccasionKey, PaletteKey, QuizAnswers, ShapeKey } from './types';

const VECTORS: { name: string; answers: QuizAnswers; top: string; score?: number }[] = [
  {
    name: 'bridal aurora bloom',
    answers: { type: 'hands', occasion: 'bride', length: 'long', shape: 'almond', palette: 'aurora', finish: 'chrome', detail: 'maximal' },
    top: 'aurora-bloom',
    score: 100,
  },
  {
    name: 'clean nude feet',
    answers: { type: 'feet', occasion: 'daily', length: 'short', shape: 'square', palette: 'nude', finish: 'french', detail: 'minimal' },
    top: 'brisa-nude',
    score: 100,
  },
  {
    name: 'tropical candy',
    answers: { type: 'hands', occasion: 'vacation', length: 'medium', shape: 'coffin', palette: 'tropics', finish: 'glitter', detail: 'maximal' },
    top: 'candy-pop',
    score: 100,
  },
  {
    name: 'secret garden feet',
    answers: { type: 'feet', occasion: 'vacation', length: 'short', shape: 'oval', palette: 'tropics', finish: 'glitter', detail: 'maximal' },
    top: 'jardin-secreto',
    score: 100,
  },
  {
    name: 'berry date both',
    answers: { type: 'both', occasion: 'date', length: 'medium', shape: 'coffin', palette: 'berry', finish: 'chrome', detail: 'delicate' },
    top: 'berry-chrome',
    score: 100,
  },
  {
    name: 'daily tortoise',
    answers: { type: 'hands', occasion: 'daily', length: 'short', shape: 'square', palette: 'nude', finish: 'gloss', detail: 'minimal' },
    top: 'cafe-tortuga',
    score: 97,
  },
];

describe('Style Finder recommendation engine', () => {
  it('has a consistent library of 12 designs', () => {
    expect(DESIGN_LIBRARY).toHaveLength(12);
    expect(new Set(DESIGN_LIBRARY.map((d) => d.id)).size).toBe(12);
    for (const design of DESIGN_LIBRARY) {
      expect(design.colors).toHaveLength(4);
      expect(design.image).toBe(`/images/designs/${design.id}.webp`);
      expect(['hands', 'feet']).toContain(design.type);
      expect(design.tag.length).toBeGreaterThan(0);
      expect(design.detail).toBeGreaterThanOrEqual(1);
      expect(design.detail).toBeLessThanOrEqual(3);
      expect(design.palettes.length).toBeGreaterThan(0);
      expect(design.finishes.length).toBeGreaterThan(0);
      expect(design.occasions.length).toBeGreaterThan(0);
      expect(design.lengths.length).toBeGreaterThan(0);
      expect(design.shapes.length).toBeGreaterThan(0);
    }
  });

  it.each(VECTORS)('returns the documented top look: $name', ({ answers, top, score }) => {
    const result = recommend(answers);
    expect(result).toHaveLength(3);
    expect(result[0].design.id).toBe(top);
    if (score !== undefined) expect(result[0].score).toBe(score);
    expect(new Set(result.map((r) => r.design.id)).size).toBe(3);
    expect(result[0].reasons.length).toBeGreaterThan(0);
    expect(result[0].reasons.length).toBeLessThanOrEqual(4);
  });

  it('sorts results by descending score with library order as tie-breaker', () => {
    const result = recommend(VECTORS[0].answers);
    expect(result[0].score).toBeGreaterThanOrEqual(result[1].score);
    expect(result[1].score).toBeGreaterThanOrEqual(result[2].score);
  });

  it('covers every possible answer combination with valid output', () => {
    const types = ['hands', 'feet', 'both'] as const;
    const occasions = Object.keys(OCCASION_META) as OccasionKey[];
    const lengths = Object.keys(LENGTH_META) as LengthKey[];
    const shapes = Object.keys(SHAPE_META) as ShapeKey[];
    const palettes = Object.keys(PALETTE_META) as PaletteKey[];
    const finishes = Object.keys(FINISH_META) as FinishKey[];
    const details = Object.keys(DETAIL_META) as DetailKey[];
    let combinations = 0;
    for (const type of types) {
      for (const occasion of occasions) {
        for (const length of lengths) {
          for (const shape of shapes) {
            for (const palette of palettes) {
              for (const finish of finishes) {
                for (const detail of details) {
                  const recs = recommend({ type, occasion, length, shape, palette, finish, detail });
                  combinations += 1;
                  expect(recs).toHaveLength(3);
                  expect(recs[0].score).toBeGreaterThanOrEqual(recs[1].score);
                  expect(recs[1].score).toBeGreaterThanOrEqual(recs[2].score);
                  for (const rec of recs) {
                    expect(rec.score).toBeGreaterThanOrEqual(0);
                    expect(rec.score).toBeLessThanOrEqual(100);
                    expect(rec.reasons.length).toBeGreaterThan(0);
                  }
                  expect(new Set(recs.map((r) => r.design.id)).size).toBe(3);
                }
              }
            }
          }
        }
      }
    }
    expect(combinations).toBe(3 * 4 * 3 * 4 * 5 * 4 * 3);
  });

  it('keeps dominant preferences aligned with the selected type', () => {
    // A feet lover with an aurora/gloss preference should still get a feet design in the top 3.
    const recs = recommend({
      type: 'feet',
      occasion: 'date',
      length: 'medium',
      shape: 'oval',
      palette: 'aurora',
      finish: 'gloss',
      detail: 'maximal',
    });
    const feetHits = recs.filter((r) => r.design.type === 'feet');
    expect(feetHits.length).toBeGreaterThan(0);
    expect(recs[0].design.type).toBe('feet');
  });

  it('suggests the right service slug for booking', () => {
    const feetAnswers: QuizAnswers = {
      type: 'feet',
      occasion: 'daily',
      length: 'short',
      shape: 'square',
      palette: 'nude',
      finish: 'french',
      detail: 'minimal',
    };
    expect(suggestedServiceFor(feetAnswers, getDesignById('brisa-nude')!)).toBe('pedicura-spa');
    const bothAnswers: QuizAnswers = { ...feetAnswers, type: 'both' };
    expect(suggestedServiceFor(bothAnswers, getDesignById('aurora-bloom')!)).toBe('combo-manos-pies');
  });
});
