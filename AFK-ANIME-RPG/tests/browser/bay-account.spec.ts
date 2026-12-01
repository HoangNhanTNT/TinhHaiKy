import { randomUUID } from 'node:crypto'
import { expect, test } from '@playwright/test'

test('recovered victory and second browser share a single account reward', async ({
  page,
  browser,
}) => {
  test.setTimeout(100000)
  const email = 'bay-' + randomUUID() + '@example.test',
    password = 'test-' + randomUUID()
  await page.goto('/')
  await page.getByRole('button', { name: 'English' }).click()
  await page.getByRole('button', { name: 'Create account' }).click()
  await page.getByLabel('Email').fill(email)
  await page.getByLabel('Password', { exact: true }).fill(password)
  await page.getByRole('button', { name: 'Create account' }).click()
  await page.locator('[data-action="open:afk"]').click()
  await expect(page.getByRole('dialog')).toContainText('Clear stage 1-1')
  await page.keyboard.press('Escape')
  await page.getByRole('button', { name: 'Enter Blackwater Bay' }).click()
  await page.getByRole('button', { name: 'Prepare for battle' }).click()
  await expect(page.locator('[data-action^="stage:"]')).toHaveCount(15)
  await page.route(
    '**/campaign/bay/finish',
    async (route) => {
      const saved = await route.fetch()
      expect(saved.status()).toBe(200)
      await route.abort()
    },
    { times: 1 },
  )
  await page.getByRole('button', { name: 'Start battle' }).click()
  await page.getByRole('button', { name: '×1', exact: true }).click()
  await page.getByRole('button', { name: '×2', exact: true }).click()
  await expect(page.getByRole('button', { name: 'Retry saving' })).toBeVisible({
    timeout: 30000,
  })
  await page.reload()
  await expect(page.locator('.hub-funds')).toContainText('3,200')
  await expect(page.locator('.xp-row')).toContainText('155')
  const other = await browser.newContext()
  try {
    const second = await other.newPage()
    await second.goto('/')
    await second.getByRole('button', { name: 'English' }).click()
    await second.getByLabel('Email').fill(email)
    await second.getByLabel('Password', { exact: true }).fill(password)
    await second.locator('form button').click()
    await second.getByRole('button', { name: 'Enter Blackwater Bay' }).click()
    await expect(
      second.getByRole('heading', { name: 'Tidecut Shoal' }),
    ).toBeVisible()
    await second.locator('[data-action="stage:0"]').click()
    await expect(second.getByText('First clear · Claimed')).toBeVisible()
    await second.getByRole('button', { name: 'Prepare for battle' }).click()
    await second.getByRole('button', { name: 'Start battle' }).click()
    await second.getByRole('button', { name: '×1', exact: true }).click()
    await second.getByRole('button', { name: '×2', exact: true }).click()
    await expect(second.locator('[data-receipt]')).toHaveText(
      'Saved · +3200 gold · +155 EXP',
      { timeout: 30000 },
    )
    await second.getByRole('button', { name: 'Leave campaign' }).click()
    await expect(second.locator('.hub-funds')).toContainText('6,400')
    await expect(second.locator('.xp-row')).toContainText('310')
    // Both clients preview the same earning period. Drop one successful response and retry it.
    await page.locator('[data-action="open:afk"]').click()
    await second.locator('[data-action="nav:hub"]').click()
    await second.locator('[data-action="open:afk"]').click()
    await expect(
      page.getByRole('button', { name: 'Collect rewards' }),
    ).toBeEnabled({ timeout: 10000 })
    await expect(
      second.getByRole('button', { name: 'Collect rewards' }),
    ).toBeEnabled({ timeout: 10000 })
    let firstReward: { gold: number; experience: number } | undefined
    await page.route(
      '**/afk/claim',
      async (route) => {
        const response = await route.fetch()
        expect(response.status()).toBe(200)
        firstReward = (await response.json()).data.reward
        await route.abort()
      },
      { times: 1 },
    )
    await Promise.all([
      page.getByRole('button', { name: 'Collect rewards' }).click(),
      second.getByRole('button', { name: 'Collect rewards' }).click(),
    ])
    await expect(page.getByRole('button', { name: 'Retry' })).toBeVisible()
    await page.getByRole('button', { name: 'Retry' }).click()
    const notice =
      'Collected · +' +
      firstReward!.gold +
      ' gold · +' +
      firstReward!.experience +
      ' EXP'
    await expect(second.getByRole('dialog')).toContainText(notice)
    await expect(page.getByRole('dialog')).toContainText(notice)
    await page.reload()
    await expect(page.locator('.hub-funds')).toContainText(
      (6400 + firstReward!.gold).toLocaleString('en-US'),
    )
  } finally {
    await other.close()
  }
})
