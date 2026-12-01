import { randomUUID } from 'node:crypto'
import { expect, test } from '@playwright/test'

async function registerPlayer(
  page: import('@playwright/test').Page,
  email: string,
  password: string,
) {
  await page.goto('/')
  await page.getByRole('button', { name: 'Tạo tài khoản' }).click()
  await page.getByLabel('Email').fill(email)
  await page.getByLabel('Mật khẩu', { exact: true }).fill(password)
  await page.getByRole('button', { name: 'Tạo tài khoản' }).click()
  await expect(
    page.getByRole('heading', { name: 'Bến Viễn Chinh' }),
  ).toBeVisible({ timeout: 15000 })
}

test('two online players see each other, chat live, recruit to DB, hit World Boss, and duel live', async ({
  browser,
}) => {
  test.setTimeout(90000)
  const ctxA = await browser.newContext()
  const ctxB = await browser.newContext()
  const pageA = await ctxA.newPage()
  const pageB = await ctxB.newPage()

  const pass = 'test-' + randomUUID()
  const nameA = 'alpha-' + randomUUID().slice(0, 6)
  const nameB = 'bravo-' + randomUUID().slice(0, 6)

  try {
    await registerPlayer(pageA, `${nameA}@example.test`, pass)
    await registerPlayer(pageB, `${nameB}@example.test`, pass)

    // Open Harbor Chat Drawer on both clients and verify presence + live chat
    await pageA.locator('[data-action="toggle-chat"]').click()
    await pageB.locator('[data-action="toggle-chat"]').click()
    await expect(pageA.locator('.drawer-captains')).toContainText(nameB, {
      timeout: 10000,
    })
    await expect(pageB.locator('.drawer-captains')).toContainText(nameA, {
      timeout: 10000,
    })

    const msg = 'Xin chào từ ' + nameA
    await pageA.locator('input[name="chatText"]').fill(msg)
    await pageA.locator('.chat-form button[type="submit"]').click()
    await expect(pageB.locator('[data-chat-feed]')).toContainText(msg, {
      timeout: 8000,
    })
    await pageA.locator('.chat-drawer [data-action="toggle-chat"]').click()
    await pageB.locator('.chat-drawer [data-action="toggle-chat"]').click()

    // Player A rolls x10 in Merchant Guild -> persisted in PostgreSQL across reload
    await pageA.locator('.game-dock').getByRole('button', { name: /Thương Hội/ }).click()
    await pageA.getByRole('button', { name: /Chiêu mộ ×10/ }).click()
    await expect(pageA.locator('.summon-card')).toHaveCount(10, {
      timeout: 8000,
    })
    await pageA.keyboard.press('Escape')
    await pageA.reload()
    await pageA.locator('.game-dock').getByRole('button', { name: /Thương Hội/ }).click()
    await expect(pageA.locator('.eligibility')).toContainText('0')
    await pageA.getByRole('button', { name: 'Lịch sử chiêu mộ' }).click()
    await expect(pageA.locator('.history-list li')).toHaveCount(1)
    await pageA.keyboard.press('Escape')

    // World Boss shared HP + Arena live duel invite
    await pageA.locator('.hud-rail-right').getByRole('button', { name: /Đấu Trường/ }).click()
    await expect(pageA.locator('.boss-altar')).toBeVisible()
    await pageA.getByRole('button', { name: /Tấn công Boss/ }).click()
    await expect(pageA.locator('.boss-altar')).toContainText(nameA, {
      timeout: 8000,
    })

    // Live Duel: Player A invites Player B -> Player B accepts -> both see result
    const rowB = pageA.locator('.online-row', { hasText: nameB })
    await rowB.getByRole('button', { name: 'Mời live' }).click()
    await expect(pageB.locator('.duel-toast')).toContainText(nameA, {
      timeout: 8000,
    })
    await pageB.locator('.duel-toast').getByRole('button', { name: 'Chấp nhận' }).click()
    await expect(pageA.getByRole('dialog')).toContainText(nameB, {
      timeout: 8000,
    })
    await expect(pageB.getByRole('dialog')).toContainText(nameA, {
      timeout: 8000,
    })
  } finally {
    await ctxA.close()
    await ctxB.close()
  }
})
