import qrcode from "./qrcode-generator";

export function createQrMatrix(value: string): boolean[][] {
  const qr = qrcode(0, "M");
  qr.addData(value);
  qr.make();
  const size = qr.getModuleCount();
  const matrix: boolean[][] = [];
  for (let row = 0; row < size; row += 1) {
    const cells: boolean[] = [];
    for (let column = 0; column < size; column += 1) {
      cells.push(qr.isDark(row, column));
    }
    matrix.push(cells);
  }
  return matrix;
}
