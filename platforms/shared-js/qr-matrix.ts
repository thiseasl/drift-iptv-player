import qrcode from "./qrcode-generator";

interface QrCode {
  addData(value: string): void;
  make(): void;
  getModuleCount(): number;
  isDark(row: number, column: number): boolean;
}

interface QrFactory {
  (typeNumber: number, errorCorrectionLevel: "L" | "M" | "Q" | "H"): QrCode;
}

export function createQrMatrix(value: string): boolean[][] {
  const create = qrcode as unknown as QrFactory;
  const qr = create(0, "M");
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
