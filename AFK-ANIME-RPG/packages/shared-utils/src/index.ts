export function toIsometric(
  col: number,
  row: number,
  width: number,
  height: number,
) {
  return { x: ((col - row) * width) / 2, y: ((col + row) * height) / 2 }
}
export function fromIsometric(
  x: number,
  y: number,
  width: number,
  height: number,
) {
  return { col: x / width + y / height, row: y / height - x / width }
}
export function apiUrl(base: string, path: string) {
  return base.replace(/\/$/, '') + '/api/v1/' + path.replace(/^\//, '')
}

export * from './bay-rules'
export * from './bay-combat'
export * from './activities'
export * from './job-tree'
