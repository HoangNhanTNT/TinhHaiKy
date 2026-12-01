import { expect, test } from '@playwright/test'

test('guest plays five stages, interrupts the Warden and resumes the saved campaign', async ({
  page,
}, info) => {
  test.setTimeout(240000)
  const errors: string[] = []
  page.on('pageerror', (e) => errors.push(e.message))
  await page.goto('/?play=bay')
  await expect(
    page.getByRole('heading', { name: 'Bến Hải Đăng' }),
  ).toBeVisible()
  await expect(
    page.getByRole('button', { name: '1–5', exact: true }),
  ).toBeDisabled()
  await page.locator('[data-action="slot:0"]').click()
  await page.locator('[data-action="slot:1"]').click()
  await expect(page.locator('[data-action="slot:0"]')).toContainText('Kael')
  for (let stage = 1; stage <= 5; stage++) {
    if (stage === 5) await page.setViewportSize({ width: 390, height: 800 })
    await page.getByRole('button', { name: 'Ra trận', exact: true }).click()
    await expect(page.locator('[data-skill]')).toHaveCount(6)
    if (stage === 1) {
      await page.getByRole('button', { name: '×1', exact: true }).click()
      await page.getByRole('button', { name: '×2', exact: true }).click()
    }
    if (stage === 2)
      await page.locator('[data-action^="target:"]').last().click()
    if (stage === 5) {
      await page.getByRole('button', { name: '×3', exact: true }).click()
      await expect(page.locator('.bay-alert[data-state="danger"]')).toBeVisible(
        { timeout: 55000 },
      )
      await page.locator('[data-action="skill:1"]').click()
      await expect(page.getByText('✦ Kael đã ngắt Quét neo')).toBeVisible()
      await page.screenshot({ path: info.outputPath('interrupt-mobile.png') })
      await expect
        .poll(() => page.evaluate(() => document.documentElement.scrollWidth))
        .toBe(390)
      await page.getByRole('button', { name: '×1', exact: true }).click()
      await page.getByRole('button', { name: '×2', exact: true }).click()
    }
    if (stage < 5) {
      await page
        .getByRole('button', { name: 'Ải tiếp theo' })
        .click({ timeout: 60000 })
    } else {
      await expect(
        page.getByRole('heading', { name: 'Đã chinh phục Vịnh Triều Đen!' }),
      ).toBeVisible({ timeout: 60000 })
      await expect(page.locator('.bay-hud')).toContainText(/Ngắt chiêu [1-9]/)
    }
  }
  await page.getByRole('button', { name: 'Rời chiến dịch' }).click()
  await page.goto('/?play=bay')
  await expect(page.getByRole('button', { name: '1–5 ✓' })).toBeEnabled()
  expect(errors).toEqual([])
})
