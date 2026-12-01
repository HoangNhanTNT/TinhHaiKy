import { expect, test } from '@playwright/test'
test('mobile tower, unlock preview, persistent books and replayable dungeons', async ({
  page,
}, info) => {
  test.setTimeout(180000)
  await page.setViewportSize({ width: 360, height: 780 })
  const errors: string[] = []
  page.on('pageerror', (e) => errors.push(e.message))
  await page.goto('/?play=tower')
  const act = (key: string) => page.locator('[data-act="' + key + '"]')
  await expect(act('start')).toBeEnabled()
  await page.locator('[data-chapter]').selectOption('49')
  await act('floor:500').click()
  await expect(act('start')).toBeDisabled()
  await expect(act('floor:500')).toContainText('BOSS')
  await act('current').click()
  await act('start').click()
  await act('speed').click()
  await act('speed').click()
  await expect(page.locator('.act-live button')).toHaveCount(6)
  await expect(act('next')).toBeVisible({ timeout: 30000 })
  await act('menu').click()
  await page.goto('/?play=tower')
  await expect(act('floor:2')).toHaveAttribute('aria-pressed', 'true')
  for (const kind of ['archive', 'forge', 'vault']) {
    if (kind === 'archive') await act('kind:archive').first().click()
    else await act('kind:' + kind).click()
    await page.locator('[data-tier]').selectOption('10')
    await expect(act('start')).toBeDisabled()
    await page.locator('[data-tier]').selectOption('1')
    await act('start').click()
    if (kind === 'archive') {
      await act('speed').click()
      await act('speed').click()
    }
    await expect(act('again')).toBeVisible({ timeout: 35000 })
    await act('menu').click()
  }
  await page.locator('summary').click()
  await expect(page.locator('details')).toContainText('Sách nâng bậc')
  await page.screenshot({
    path: info.outputPath('mobile-dungeons.png'),
    fullPage: true,
  })
  for (const width of [320, 390, 768, 1280]) {
    await page.setViewportSize({ width, height: 800 })
    expect(
      await page.evaluate(() => document.documentElement.scrollWidth),
    ).toBe(width)
  }
  expect(errors).toEqual([])
})
