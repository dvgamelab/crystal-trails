// Material del Mundo 3 aplicado sobre siluetas.
//
// REPARTO DE TRABAJO. El script de PowerShell dibuja la FORMA de cada macroforma con
// poligonos y curvas de GDI+ sobre una mascara; este nucleo la rellena con MATERIAL:
// basalto columnar, grietas incandescentes, costra de ceniza en las caras que miran
// al cielo, luz de canto y oclusion. Es la misma division que funciono en el hielo,
// donde la forma la ponia el atlas y el material el raster.
//
// Es C# por lo mismo que `ice_raster.cs`: son seis hojas de 1536x1024, o sea nueve
// millones de pixeles con varias pasadas cada uno. En PowerShell no termina.
//
// La paleta la fija la fase 1 de CT-BL-022: basalto indigo (272 grados) y la lava
// como UNICO color caliente de la pantalla.
using System;

public static class VolcanoAtlas
{
    // Codigos de mascara. Los pinta el generador antes de llamar aqui.
    public const byte Empty = 0;
    public const byte Body = 1;    // masa de basalto
    public const byte Hot = 2;     // veta de lava forzada: colada, grieta abierta
    public const byte Crystal = 3; // obsidiana / cristal de azufre

    public static int[] Buf;
    public static byte[] Mask;
    public static int W, H, Seed;
    public static int[] Rock;  // 9 tonos, oscuro -> claro
    public static int[] Lava;  // 5 tonos
    public static int[] Ash;   // 3 tonos

    static readonly int[] Bayer = {
        0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5
    };

    public static void Configure(int[] buffer, byte[] mask, int w, int h, int seed,
        int[] rock, int[] lava, int[] ash)
    {
        Buf = buffer; Mask = mask; W = w; H = h; Seed = seed;
        Rock = rock; Lava = lava; Ash = ash;
    }

    static double BayerT(int x, int y)
    {
        int mx = ((x % 4) + 4) % 4, my = ((y % 4) + 4) % 4;
        return (Bayer[my * 4 + mx] + 0.5) / 16.0;
    }

    static double H01(int x, int y, int s)
    {
        long n = ((long)x * 374761393L + (long)y * 668265263L + (long)s * 1442695040L) & 0x7FFFFFFFL;
        n = ((n ^ (n >> 13)) * 1274126177L) & 0x7FFFFFFFL;
        n = (n ^ (n >> 16)) & 0x7FFFFFFFL;
        return (n % 10000) / 10000.0;
    }

    static double Noise(double fx, double fy, int s)
    {
        int x0 = (int)Math.Floor(fx), y0 = (int)Math.Floor(fy);
        double tx = fx - x0, ty = fy - y0;
        tx = tx * tx * (3.0 - 2.0 * tx); ty = ty * ty * (3.0 - 2.0 * ty);
        double v00 = H01(x0, y0, s), v10 = H01(x0 + 1, y0, s);
        double v01 = H01(x0, y0 + 1, s), v11 = H01(x0 + 1, y0 + 1, s);
        double a = v00 + (v10 - v00) * tx, b = v01 + (v11 - v01) * tx;
        return a + (b - a) * ty;
    }

    static int Clamp(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }

    static bool Inside(int x, int y) { return x >= 0 && y >= 0 && x < W && y < H; }

    static byte MaskAt(int x, int y)
    {
        if (!Inside(x, y)) return Empty;
        return Mask[y * W + x];
    }

    static bool Solid(int x, int y) { return MaskAt(x, y) != Empty; }

    static int Mix(int a, int b, double t)
    {
        int ar = (a >> 16) & 255, ag = (a >> 8) & 255, ab = a & 255;
        int br = (b >> 16) & 255, bg = (b >> 8) & 255, bb = b & 255;
        return unchecked((int)0xFF000000)
            | (Clamp((int)Math.Round(ar * (1 - t) + br * t), 0, 255) << 16)
            | (Clamp((int)Math.Round(ag * (1 - t) + bg * t), 0, 255) << 8)
            | Clamp((int)Math.Round(ab * (1 - t) + bb * t), 0, 255);
    }

    // Profundidad bajo la cara superior de la propia pieza. Manda el material: la
    // ceniza se posa arriba, las grietas arden abajo.
    static int[] _depth;

    public static void BuildDepth()
    {
        _depth = new int[W * H];
        for (int x = 0; x < W; x++)
        {
            int top = -1;
            for (int y = 0; y < H; y++)
            {
                if (!Solid(x, y)) { top = -1; _depth[y * W + x] = -1; continue; }
                if (top < 0) top = y;
                _depth[y * W + x] = y - top;
            }
        }
    }

    // Columnas de basalto. La distancia vertical pesa 0,40, asi que las celdas salen
    // altas y estrechas: es lo que separa una columnata de un adoquinado.
    static void Column(int x, int y, out double rim, out double tone, out double variant)
    {
        const int gx0 = 17, gy0 = 44;
        int gx = (int)Math.Floor(x / (double)gx0), gy = (int)Math.Floor(y / (double)gy0);
        double f1 = double.MaxValue, f2 = double.MaxValue;
        double bt = 0.0, bv = 0.0;
        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++)
            {
                int cx = gx + dx, cy = gy + dy;
                double px = cx * gx0 + 3.0 + H01(cx, cy, Seed) * (gx0 - 6);
                double py = cy * gy0 + 5.0 + H01(cx, cy, Seed + 7) * (gy0 - 10);
                double ddx = px - x, ddy = (py - y) * 0.40;
                double d = Math.Sqrt(ddx * ddx + ddy * ddy);
                if (d < f1)
                {
                    f2 = f1; f1 = d;
                    bt = H01(cx, cy, Seed + 13); bv = H01(cx, cy, Seed + 29);
                }
                else if (d < f2) f2 = d;
            }
        rim = f2 - f1; tone = bt; variant = bv;
    }

    public static void PaintBody()
    {
        for (int y = 0; y < H; y++)
        {
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                byte cell = Mask[i];
                if (cell == Empty) { Buf[i] = 0; continue; }

                int depth = _depth[i];
                double rim, tone, variant;
                Column(x, y, out rim, out tone, out variant);
                double band = Noise(x / 34.0, y / 21.0, Seed + 11);
                double grain = Noise(x / 7.5, y / 6.0, Seed + 23);

                if (cell == Crystal)
                {
                    // Obsidiana: facetas grandes, casi sin grano, con un brillo alto
                    // en la mitad superior izquierda de cada faceta.
                    int idx = 3;
                    idx += tone < 0.33 ? 0 : (tone < 0.72 ? 2 : 4);
                    if (rim < 1.5) idx = 1;
                    else if (grain > 0.78) idx += 1;
                    Buf[i] = Rock[Clamp(idx, 0, Rock.Length - 1)];
                    continue;
                }

                if (cell == Hot)
                {
                    double heat = 0.35 + 0.65 * grain;
                    int li = heat < 0.45 ? 1 : (heat < 0.68 ? 2 : (heat < 0.86 ? 3 : 4));
                    Buf[i] = Lava[li];
                    continue;
                }

                // Cuerpo de basalto.
                int index = 4;
                index += tone < 0.22 ? -1 : (tone < 0.60 ? 0 : (tone < 0.87 ? 1 : 2));
                index += band < 0.32 ? -1 : (band > 0.70 ? 1 : 0);
                if (grain > 0.83) index += 1; else if (grain < 0.15) index -= 1;

                bool seam = rim < 1.25;
                if (seam) index = 0;                       // junta entre columnas
                else if (rim < 2.3) index -= 1;            // oclusion junto a la junta

                // Las grietas arden cuanto mas hondo, que es lo que hace leer
                // "el magma sube desde abajo". Arriba son juntas oscuras y basta.
                if (seam && depth > 26)
                {
                    double glow = Math.Min(1.0, (depth - 26) / 120.0);
                    glow *= glow;
                    double ridge = Noise(x / 13.0, y / 29.0, Seed + 41);
                    if (ridge > 0.42 && glow > 0.06)
                    {
                        double hot = glow * (0.55 + 0.45 * ridge);
                        int li = hot < 0.22 ? 0 : (hot < 0.42 ? 1 : (hot < 0.66 ? 2 : 3));
                        Buf[i] = Lava[li];
                        continue;
                    }
                }

                Buf[i] = Rock[Clamp(index, 0, Rock.Length - 1)];
            }
        }
    }

    // Costra de ceniza en las caras que miran al cielo. Se posa donde hay hueco
    // encima, con espesor irregular y cola tramada hacia el basalto.
    public static void PaintAsh()
    {
        for (int x = 0; x < W; x++)
        {
            for (int y = 0; y < H; y++)
            {
                if (!Solid(x, y) || Solid(x, y - 1)) continue;
                if (MaskAt(x, y) == Hot) break;
                int thickness = 2 + (int)Math.Round(
                    2.2 * Noise(x / 15.0, y / 9.0, Seed + 61)
                    + 1.6 * Noise(x / 5.0, y / 4.0, Seed + 63));
                thickness = Clamp(thickness, 1, 7);
                for (int d = 0; d < thickness + 2; d++)
                {
                    int py = y + d;
                    if (!Solid(x, py) || MaskAt(x, py) == Hot) break;
                    double f = d / (double)(thickness + 1);
                    if (f > 0.68 && BayerT(x, py) < (f - 0.68) / 0.36) continue;
                    int idx = f < 0.28 ? 2 : (f < 0.66 ? 1 : 0);
                    Buf[py * W + x] = Ash[idx];
                }
                break;
            }
        }
    }

    // Luz de canto y oclusion. La direccion es la de la guia de arte: 45 grados
    // arriba-izquierda. Da volumen sin necesidad de contorno negro.
    public static void PaintEdges()
    {
        int[] source = (int[])Buf.Clone();
        for (int y = 0; y < H; y++)
        {
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                if (!Solid(x, y)) continue;
                if (MaskAt(x, y) == Hot) continue;
                bool litEdge = !Solid(x - 1, y) || !Solid(x, y - 1);
                bool darkEdge = !Solid(x + 1, y) || !Solid(x, y + 1);
                bool nearLit = !Solid(x - 2, y) || !Solid(x, y - 2);
                if (litEdge)
                    Buf[i] = Mix(source[i], Rock[Rock.Length - 1], 0.55);
                else if (nearLit)
                    Buf[i] = Mix(source[i], Rock[Rock.Length - 2], 0.28);
                else if (darkEdge)
                    Buf[i] = Mix(source[i], Rock[0], 0.62);
            }
        }
    }

    // Resplandor derramado desde la lava. La fase 1 midio que por encima de 0,25 el
    // derrame arrastra el tono medio de la roca al magenta y se come la vida roja del
    // HUD; se queda pegado a la grieta.
    public static void PaintGlow(double strength, double radius)
    {
        int[] source = (int[])Buf.Clone();
        int reach = (int)Math.Ceiling(radius);
        for (int y = 0; y < H; y++)
        {
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                if (!Solid(x, y)) continue;
                if (IsLava(source[i])) continue;
                double near = 0.0;
                for (int dy = -reach; dy <= reach; dy++)
                    for (int dx = -reach; dx <= reach; dx++)
                    {
                        int nx = x + dx, ny = y + dy;
                        if (!Inside(nx, ny)) continue;
                        if (!IsLava(source[ny * W + nx])) continue;
                        double d = Math.Sqrt(dx * dx + dy * dy);
                        double c = 1.0 - d / (radius + 0.8);
                        if (c > near) near = c;
                    }
                if (near <= 0.03) continue;
                if (BayerT(x, y) < near * strength)
                    Buf[i] = Mix(source[i], Lava[1], 0.5 * strength + 0.2);
                else
                    Buf[i] = Mix(source[i], Lava[0], 0.3 * strength * near);
            }
        }
    }

    static bool IsLava(int argb)
    {
        for (int i = 0; i < Lava.Length; i++) if (Lava[i] == argb) return true;
        return false;
    }

    /// Cuenta pixeles opacos por celda de la rejilla 4x3, para que el generador
    /// pueda comprobar que ninguna casilla salio vacia.
    public static int CellCoverage(int col, int row)
    {
        int left = col * W / 4, right = (col + 1) * W / 4;
        int top = row * H / 3, bottom = (row + 1) * H / 3;
        int total = 0;
        for (int y = top; y < bottom; y++)
            for (int x = left; x < right; x++)
                if (Solid(x, y)) total++;
        return total;
    }
}
