import { randomUUID } from 'node:crypto'
import { test, expect } from '@playwright/test'

test('loads Phaser, registers a player and navigates the responsive hub', async ({
  page,
}, testInfo) => {
  const failures: string[] = []
  page.on('pageerror', (error) => failures.push(error.message))
  await page.goto('/')
  await expect(
    page.getByRole('heading', { name: 'Lên đường viễn chinh' }),
  ).toBeVisible()
  await expect(page.locator('canvas')).toBeVisible()
  await page.getByRole('button', { name: 'English' }).click()
  await page.getByRole('button', { name: 'Create account' }).click()
  await page
    .getByLabel('Email')
    .fill('browser-' + randomUUID() + '@example.test')
  await page
    .getByLabel('Password', { exact: true })
    .fill('browser-' + randomUUID())
  await page.getByRole('button', { name: 'Create account' }).click()
  await expect(
    page.getByRole('heading', { name: 'Expedition Harbor' }),
  ).toBeVisible()
  await page.screenshot({
    path: testInfo.outputPath('hub-desktop.png'),
    fullPage: true,
  })
  await page.getByRole('button', { name: 'Enter Blackwater Bay' }).click()
  await expect(page.getByRole('heading', { name: 'Beacon Dock' })).toBeVisible()
  await page.screenshot({
    path: testInfo.outputPath('adventure-desktop.png'),
    fullPage: true,
  })
  await page.getByRole('button', { name: 'Prepare for battle' }).click()
  await expect(page.getByRole('button', { name: 'Start battle' })).toBeVisible()
  await page.getByRole('button', { name: 'Leave campaign' }).click()
  await expect(
    page.getByRole('heading', { name: 'Adventure Map' }),
  ).toBeVisible()
  await page.getByRole('switch', { name: /Auto Progression/ }).click()
  await expect(
    page.getByRole('switch', { name: /Auto Progression/ }),
  ).toHaveAttribute('aria-checked', 'true')
  await page.getByRole('button', { name: /Mistwood/ }).click()
  await expect(
    page.getByText('Clear the previous stage to unlock.'),
  ).toBeVisible()
  await page.locator('.hud-rail-right').getByRole('button', { name: /Tower/ }).click()
  await page.locator('[data-chapter]').selectOption('1')
  await page.locator('[data-act="floor:20"]').click()
  await expect(page.locator('.act-hero small')).toContainText('Boss floor')
  await expect(page.getByRole('button', {name:'Enter battle'})).toBeDisabled()
  await page.screenshot({
    path: testInfo.outputPath('tower-desktop.png'),
    fullPage: true,
  })
  await page.getByRole('button', { name: 'Leaderboard' }).click()
  await expect(page.getByRole('dialog').getByRole('heading',{name:'Leaderboard'})).toBeVisible()
  await page.keyboard.press('Escape')
  await page.getByRole('button',{name:'Leave activities'}).click()
  await page.locator('.game-dock').getByRole('button', { name: /Merchant Guild/ }).click()
  await page.getByRole('button', { name: 'Limited event' }).click()
  await expect(
    page.getByRole('heading', { name: 'Tide Festival' }),
  ).toBeVisible()
  await expect(page.getByText('Maximum recruit rank')).toBeVisible()
  await expect(page.locator('.rate-grid > div')).toHaveCount(9)
  await page.screenshot({
    path: testInfo.outputPath('guild-desktop.png'),
    fullPage: true,
  })
  await page.getByRole('button', { name: /Recruit ×10/ }).click()
  await expect(page.locator('.summon-card')).toHaveCount(10, { timeout: 6000 })
  await page.keyboard.press('Escape')
  await page.getByRole('button', { name: 'Preview recruitment animation' }).click()
  await expect(page.locator('.summon-card.is-single')).toBeVisible({ timeout: 5000 })
  await page.keyboard.press('Escape')
  await page.getByRole('button', { name: 'View ranks' }).click()
  await expect(
    page.getByRole('dialog').getByText('Special Job 4 challenge'),
  ).toBeVisible()
  await page.keyboard.press('Escape')
  await page.setViewportSize({ width: 390, height: 740 })
  for (const screen of [
    'Expedition Harbor',
    'Adventure Map',
    'Heroes',
    'Merchant Guild',
  ]) {
    await page
      .locator('.game-dock')
      .getByRole('button', { name: new RegExp(screen) })
      .click()
    await expect(
      page.getByRole('heading', { name: screen, exact: true }),
    ).toBeVisible()
    await expect
      .poll(() => page.evaluate(() => document.documentElement.scrollWidth))
      .toBe(390)
  }
  await page.screenshot({
    path: testInfo.outputPath('guild-mobile.png'),
    fullPage: true,
  })
  await page.locator('[data-action="open:settings"]').click()
  await page.getByRole('button', { name: 'Enter development yard' }).click()
  await expect(
    page.getByRole('heading', { name: '2.5D development yard' }),
  ).toBeVisible()
  await page.getByRole('button', { name: 'Return to harbor' }).click()
  await page.reload()
  await expect(
    page.getByRole('heading', { name: 'Expedition Harbor' }),
  ).toBeVisible()
  await page.locator('[data-action="open:settings"]').click()
  await page.getByRole('button', { name: 'Sign out' }).click()
  await expect(
    page.getByRole('heading', { name: 'Begin your expedition' }),
  ).toBeVisible()
  expect(failures).toEqual([])
})

test('admin shell initializes independently', async ({ page }) => {
  await page.goto('http://127.0.0.1:5174')
  await expect(
    page.getByRole('heading', { name: 'Admin sign-in' }),
  ).toBeVisible()
  if (!process.env.SEED_ADMIN_EMAIL || !process.env.SEED_ADMIN_PASSWORD)
    throw new Error(
      'Provide development seed credentials for browser verification.',
    )
  await page.getByLabel('Email').fill(process.env.SEED_ADMIN_EMAIL)
  await page.getByLabel('Password').fill(process.env.SEED_ADMIN_PASSWORD)
  await page.getByRole('button', { name: 'Sign in' }).click()
  await expect(
    page.getByRole('heading', { name: 'System overview' }),
  ).toBeVisible()
  await expect(page.getByRole('heading', { name: 'PostgreSQL' })).toBeVisible()
  await page.getByText('World', { exact: true }).click()
  await expect(page.getByText('Players', { exact: false })).toBeVisible()
  await page.getByRole('button', { name: 'Sign out' }).click()
  await expect(
    page.getByRole('heading', { name: 'Admin sign-in' }),
  ).toBeVisible()
})
