import { accrue } from './afk-rewards'
const start = Date.UTC(2026, 0, 1)
const milestones = [{ stage: 1, finishedAt: new Date(start) }]
test('partial units survive frequent collections and a backwards clock earns nothing', () => {
  const first = accrue(milestones, null, start + 5000)
  expect(first.chest).toMatchObject({ gold: 1, experience: 0 })
  const last = {
    claimedAt: new Date(start + 5000),
    goldRemainder: first.goldRemainder,
    experienceRemainder: first.experienceRemainder,
  }
  const later = accrue(milestones, last, start + 20000)
  expect(later.chest).toMatchObject({ gold: 4, experience: 1 })
  expect(accrue(milestones, last, start - 1000).chest).toMatchObject({
    elapsedMs: 0,
    gold: 0,
    experience: 0,
  })
})
