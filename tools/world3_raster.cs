// Nucleo raster del terreno del Mundo 3 (Tierras Volcanicas).
//
// Es hermano de `ice_raster.cs` y comparte su estructura, pero el material esta
// INVERTIDO en lo que importa:
//
//   hielo                                volcan
//   -----                                ------
//   adoquines equiaxiales                columnas: la distancia vertical pesa 0,40
//   vetas CLARAS entre bloques           juntas OSCURAS entre columnas
//   la profundidad APAGA el dibujo       la profundidad ENCIENDE las grietas
//   manto de nieve grueso                costra de ceniza fina
//   carambanos colgando                  goterones de lava solidificada
//
// La ultima es la que cuenta: que la luz crezca hacia abajo es lo que hace leer
// "el magma sube desde abajo" en vez de "una cueva oscura".
//
// La rejilla ASCII sigue siendo la unica autoridad de colision y este codigo nunca
// pinta terreno fuera de las celdas '#' y 'S'. Las celdas de lava quedan
// TRANSPARENTES a proposito: las dibuja la capa de tiles animados, que segun la
// medicion de la fase 4 cuesta un solo draw call.
using System;

public static class VolcanoRaster
{
    public const int Tile = 32;

    public const byte SymAir = 0;
    public const byte SymRock = 1;      // '#' basalto
    public const byte SymStone = 2;     // 'S' roca dura / obsidiana masiva
    public const byte SymPlatform = 3;  // '='
    public const byte SymMarker = 4;    // entidades, pickups, peligros
    public const byte SymLava = 5;      // 'L' terreno letal

    // Indices de paleta: 0..8 rampa de basalto, 9..13 lava, 14..16 ceniza.
    public const int RockCount = 9;
    public const int LavaBase = 9;
    public const int AshBase = 14;

    public static int W, H, MapW, MapH, Seed;
    public static byte[] Sym;
    public static int[] Pal;
    public static int[] Terrain;
    public static int[] Front;
    public static int[] Depth;
    public static byte[] Protect;

    public static double Ratio64, Ratio128;
    public static long GradedPixels, ProtectedPixels, TerrainPixels, FrontPixels;
    public static int SampledColors;

    static readonly int[] Bayer = {
        0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5
    };

    public static void Configure(int w, int h, int mapW, int mapH,
        byte[] sym, int[] pal, int seed)
    {
        W = w; H = h; MapW = mapW; MapH = mapH; Sym = sym; Pal = pal; Seed = seed;
        Terrain = new int[w * h];
        Front = new int[w * h];
        Depth = new int[w * h];
        Protect = new byte[w * h];
        Ratio64 = double.NaN; Ratio128 = double.NaN;
        GradedPixels = 0; ProtectedPixels = 0;
        TerrainPixels = 0; FrontPixels = 0; SampledColors = 0;
    }

    static byte SymAt(int cx, int cy)
    {
        if (cx < 0 || cy < 0 || cx >= MapW || cy >= MapH) return SymAir;
        return Sym[cy * MapW + cx];
    }

    static bool IsTerrain(byte s) { return s == SymRock || s == SymStone; }

    static byte SymAtPixel(int x, int y)
    {
        if (x < 0 || y < 0 || x >= W || y >= H) return SymAir;
        return SymAt(x / Tile, y / Tile);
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
    static int Rock(int i) { return Pal[Clamp(i, 0, RockCount - 1)]; }
    static int Lava(int i) { return Pal[LavaBase + Clamp(i, 0, 4)]; }
    static int Ash(int i) { return Pal[AshBase + Clamp(i, 0, 2)]; }

    static void Put(int[] buffer, int x, int y, int argb)
    {
        if (x < 0 || y < 0 || x >= W || y >= H) return;
        buffer[y * W + x] = argb;
    }

    static int Get(int[] buffer, int x, int y)
    {
        if (x < 0 || y < 0 || x >= W || y >= H) return 0;
        return buffer[y * W + x];
    }

    static int Scale(int argb, double f)
    {
        int a = (argb >> 24) & 255;
        return (a << 24)
            | (Clamp((int)Math.Round(((argb >> 16) & 255) * f), 0, 255) << 16)
            | (Clamp((int)Math.Round(((argb >> 8) & 255) * f), 0, 255) << 8)
            | Clamp((int)Math.Round((argb & 255) * f), 0, 255);
    }

    static int Mix(int argb, int target, double t)
    {
        int a = (argb >> 24) & 255;
        return (a << 24)
            | (Clamp((int)Math.Round(((argb >> 16) & 255) * (1 - t) + ((target >> 16) & 255) * t), 0, 255) << 16)
            | (Clamp((int)Math.Round(((argb >> 8) & 255) * (1 - t) + ((target >> 8) & 255) * t), 0, 255) << 8)
            | Clamp((int)Math.Round((argb & 255) * (1 - t) + (target & 255) * t), 0, 255);
    }

    static double Luma(int argb)
    {
        return 0.2126 * ((argb >> 16) & 255) + 0.7152 * ((argb >> 8) & 255)
            + 0.0722 * (argb & 255);
    }

    public static void BuildDepth()
    {
        for (int i = 0; i < Depth.Length; i++) Depth[i] = -1;
        for (int x = 0; x < W; x++)
        {
            int top = -1;
            for (int y = 0; y < H; y++)
            {
                if (!IsTerrain(SymAtPixel(x, y))) { top = -1; continue; }
                if (top < 0) top = y;
                Depth[y * W + x] = y - top;
            }
        }
    }

    // Columnas de basalto: la distancia vertical pesa menos, asi que las celdas
    // salen altas y estrechas.
    static void Column(int x, int y, int grid, int s,
        out double rim, out double tone, out double variant)
    {
        int gy0 = (int)(grid * 3.4);
        int gx = (int)Math.Floor(x / (double)grid);
        int gy = (int)Math.Floor(y / (double)gy0);
        double f1 = double.MaxValue, f2 = double.MaxValue;
        double bt = 0.0, bv = 0.0;
        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++)
            {
                int cx = gx + dx, cy = gy + dy;
                double px = cx * grid + 2.0 + H01(cx, cy, s) * (grid - 4);
                double py = cy * gy0 + 4.0 + H01(cx, cy, s + 7) * (gy0 - 8);
                double ddx = px - x, ddy = (py - y) * 0.40;
                double d = Math.Sqrt(ddx * ddx + ddy * ddy);
                if (d < f1)
                {
                    f2 = f1; f1 = d;
                    bt = H01(cx, cy, s + 13); bv = H01(cx, cy, s + 29);
                }
                else if (d < f2) f2 = d;
            }
        rim = f2 - f1; tone = bt; variant = bv;
    }

    public static void PaintMass()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
            for (int cx = 0; cx < MapW; cx++)
            {
                byte symbol = SymAt(cx, cy);
                if (!IsTerrain(symbol)) continue;
                bool stone = symbol == SymStone;
                int grid = stone ? 21 : 15;
                int siteSeed = Seed + (stone ? 101 : 53);
                int center = stone ? 3 : 4;

                for (int ly = 0; ly < Tile; ly++)
                {
                    int y = cy * Tile + ly;
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        double rim, tone, variant;
                        Column(x, y, grid, siteSeed, out rim, out tone, out variant);
                        double band = Noise(x / 38.0, y / 24.0, Seed + 11);
                        double grain = Noise(x / 8.0, y / 6.5, Seed + 23);
                        int depth = Depth[y * W + x];

                        int index = center;
                        index += tone < 0.22 ? -1 : (tone < 0.60 ? 0 : (tone < 0.87 ? 1 : 2));
                        index += band < 0.32 ? -1 : (band > 0.70 ? 1 : 0);
                        if (grain > 0.83) index += 1; else if (grain < 0.15) index -= 1;

                        bool seam = rim < (stone ? 1.05 : 1.30);
                        if (seam) index = 0;
                        else if (rim < (stone ? 2.0 : 2.4)) index -= 1;

                        // LA INVERSION. En el hielo la profundidad apaga; aqui
                        // enciende las juntas, y solo las juntas: el cuerpo sigue
                        // oscureciendose para que la grieta destaque contra el.
                        if (seam && depth > 22)
                        {
                            double glow = Math.Min(1.0, (depth - 22) / 130.0);
                            glow *= glow;
                            double vein = Noise(x / 14.0, y / 31.0, Seed + 41);
                            if (vein > 0.40 && glow > 0.05)
                            {
                                double hot = glow * (0.5 + 0.5 * vein);
                                int li = hot < 0.20 ? 0 : (hot < 0.40 ? 1 : (hot < 0.66 ? 2 : 3));
                                Terrain[y * W + x] = Lava(li);
                                Protect[y * W + x] = 1;
                                continue;
                            }
                        }

                        // Obsidiana incrustada: rara, por celda y no por pixel.
                        if (!seam && variant > 0.945 && depth > 18)
                        {
                            int reach = 3 + (int)(2.99 * H01(x - lx, y - ly, Seed + 31));
                            int gdx = x % grid - grid / 2, gdy = (y % (int)(grid * 3.4)) - (int)(grid * 1.7);
                            if (Math.Abs(gdx) + Math.Abs(gdy) / 2 <= reach)
                            {
                                Terrain[y * W + x] = gdx + gdy < 0 ? Rock(8) : Rock(1);
                                continue;
                            }
                        }

                        Terrain[y * W + x] = Rock(index);
                    }
                }
            }
        }
    }

    static int AshHeight(int x)
    {
        double bank = Noise(x / 33.0, 1.5, Seed + 141);
        double ripple = Noise(x / 7.5, 6.5, Seed + 143);
        return Clamp((int)Math.Round(0.5 + 2.2 * bank + 1.8 * ripple), 1, 4);
    }

    /// La ceniza es un POLVO, no una losa.
    ///
    /// La primera version reservaba el tono mas claro para la fila superior y salia
    /// una cinta de hormigon recorriendo todo el suelo: en un bioma cuyo protagonista
    /// es la grieta encendida, el remate no puede ser lo mas luminoso de la pantalla.
    /// Ahora manda el tono medio, el claro aparece salpicado y el borde inferior se
    /// engrana con la roca por tramado.
    static void AshColumn(int x, int top, int height, bool ragged)
    {
        int reach = ragged ? height + 2 : height;
        for (int dy = 0; dy < reach; dy++)
        {
            int y = top + dy;
            double threshold = BayerT(x, y);
            double f = dy / (double)Math.Max(1, height + 1);
            if (ragged && f > 0.55 && threshold < (f - 0.55) / 0.40) continue;
            int index = 1;
            if (f > 0.62) index = 0;
            else if (H01(x, y, Seed + 151) > 0.88) index = 2;
            Put(Terrain, x, y, Ash(index));
        }
    }

    /// Costra de ceniza. Es FINA a proposito: la nieve del hielo era el remate
    /// dominante, pero aqui lo que tiene que mandar es la roca y su grieta.
    public static void PaintAshBed()
    {
        for (int cy = 0; cy < MapH; cy++)
            for (int cx = 0; cx < MapW; cx++)
            {
                if (!IsTerrain(SymAt(cx, cy))) continue;
                if (IsTerrain(SymAt(cx, cy - 1))) continue;
                for (int lx = 0; lx < Tile; lx++)
                {
                    int x = cx * Tile + lx;
                    AshColumn(x, cy * Tile, AshHeight(x), true);
                }
            }
    }

    /// Labio transitable y cantos. Va DESPUES de las macroformas por la misma razon
    /// que en el hielo: la linea que se pisa no puede quedar sepultada.
    public static void PaintSurfaceFinish()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
            for (int cx = 0; cx < MapW; cx++)
            {
                byte symbol = SymAt(cx, cy);
                if (!IsTerrain(symbol)) continue;
                bool top = !IsTerrain(SymAt(cx, cy - 1));
                bool left = !IsTerrain(SymAt(cx - 1, cy));
                bool right = !IsTerrain(SymAt(cx + 1, cy));
                bool bottom = !IsTerrain(SymAt(cx, cy + 1));

                if (top)
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        AshColumn(x, cy * Tile, 1 + (int)(1.99 * H01(x, cy, Seed + 63)), false);
                    }

                if (left)
                    for (int ly = 0; ly < Tile; ly++)
                    {
                        int y = cy * Tile + ly;
                        int reach = 1 + (int)(1.99 * Noise(y / 6.0, 0.5, Seed + 71));
                        for (int lx = 0; lx < reach; lx++)
                            Put(Terrain, cx * Tile + lx, y, Rock(lx == 0 ? 8 : 7));
                    }
                if (right)
                    for (int ly = 0; ly < Tile; ly++)
                    {
                        int y = cy * Tile + ly;
                        int reach = 2 + (int)(1.99 * Noise(y / 5.0, 9.5, Seed + 73));
                        for (int lx = 0; lx < reach; lx++)
                        {
                            int x = cx * Tile + (Tile - 1 - lx);
                            Put(Terrain, x, y, Scale(Get(Terrain, x, y), lx == 0 ? 0.50 : 0.70));
                        }
                    }
                if (bottom)
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        int reach = 2 + (int)(1.99 * Noise(x / 7.0, 3.5, Seed + 79));
                        for (int ly = 0; ly < reach; ly++)
                        {
                            int y = cy * Tile + (Tile - 1 - ly);
                            if (Depth[y * W + x] < 6) continue;
                            Put(Terrain, x, y, Scale(Get(Terrain, x, y), ly == 0 ? 0.46 : 0.66));
                        }
                    }
            }
        }
    }

    /// La roca que toca la colada se calienta. Es lo que impide que una isla de
    /// basalto sobre lava se lea como recortada y pegada encima.
    public static void PaintLavaContact()
    {
        for (int cy = 0; cy < MapH; cy++)
            for (int cx = 0; cx < MapW; cx++)
            {
                if (!IsTerrain(SymAt(cx, cy))) continue;
                for (int side = 0; side < 4; side++)
                {
                    int nx = cx + (side == 0 ? -1 : side == 1 ? 1 : 0);
                    int ny = cy + (side == 2 ? -1 : side == 3 ? 1 : 0);
                    if (SymAt(nx, ny) != SymLava) continue;
                    for (int t = 0; t < Tile; t++)
                        for (int d = 0; d < 7; d++)
                        {
                            int x, y;
                            if (side == 0) { x = cx * Tile + d; y = cy * Tile + t; }
                            else if (side == 1) { x = cx * Tile + Tile - 1 - d; y = cy * Tile + t; }
                            else if (side == 2) { x = cx * Tile + t; y = cy * Tile + d; }
                            else { x = cx * Tile + t; y = cy * Tile + Tile - 1 - d; }
                            double heat = 1.0 - d / 7.0;
                            if (BayerT(x, y) > heat * 0.85) continue;
                            Put(Terrain, x, y, Mix(Get(Terrain, x, y), Lava(1), 0.30 + 0.45 * heat));
                        }
                }
            }
    }

    static double GradeFactor(int depth)
    {
        if (depth <= 14) return 1.0;
        if (depth <= 80) return 1.0 - 0.30 * ((depth - 14) / 66.0);
        return Math.Max(0.58, 0.70 - 0.12 * ((depth - 80) / 120.0));
    }

    /// Apaga el CUERPO con la profundidad. Las grietas y la obsidiana estan marcadas
    /// y se resisten, asi que el contraste entre roca y veta crece hacia abajo en vez
    /// de perderse: es la mitad del efecto de "el magma sube".
    public static void ApplyDepthGrade()
    {
        double in64 = 0.0, out64 = 0.0, in128 = 0.0, out128 = 0.0;
        long count64 = 0, count128 = 0;
        int deepTint = (255 << 24) | (30 << 16) | (18 << 8) | 52;

        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                int depth = Depth[i];
                if (depth < 0 || depth <= 14) continue;
                int argb = Terrain[i];
                double input = Luma(argb);
                double factor = GradeFactor(depth);
                factor *= 1.0 + 0.012 * Math.Sin((x + Seed * 3) / 181.0)
                    + 0.008 * Math.Sin((y - Seed * 2) / 97.0);

                if (Protect[i] != 0)
                {
                    factor = Math.Min(1.06, factor + 0.30);
                    ProtectedPixels++;
                }

                int graded = Scale(Mix(argb, deepTint, Protect[i] != 0 ? 0.0 : 0.16), factor);
                Terrain[i] = graded;
                double output = Luma(graded);
                if (depth >= 56 && depth <= 72) { in64 += input; out64 += output; count64++; }
                if (depth >= 120 && depth <= 136) { in128 += input; out128 += output; count128++; }
                GradedPixels++;
            }

        Ratio64 = in64 > 0.0 ? out64 / in64 : double.NaN;
        Ratio128 = in128 > 0.0 ? out128 / in128 : double.NaN;
    }

    // -----------------------------------------------------------------------
    // Capa delantera
    // -----------------------------------------------------------------------

    static void Drip(int x, int y, int length)
    {
        int width = length >= 9 ? 2 : 1;
        for (int step = 0; step < length; step++)
        {
            double t = step / (double)Math.Max(1, length - 1);
            int half = t > 0.7 ? 0 : (width - 1);
            for (int dx = -half; dx <= half; dx++)
            {
                int index = step == 0 ? 3 : (t > 0.85 ? 0 : (dx < 0 ? 6 : 4));
                Put(Front, x + dx, y + step, Rock(index));
            }
        }
    }

    public static void PaintPlatformBody()
    {
        for (int cy = 0; cy < MapH; cy++)
            for (int cx = 0; cx < MapW; cx++)
            {
                if (SymAt(cx, cy) != SymPlatform) continue;
                bool openLeft = SymAt(cx - 1, cy) != SymPlatform;
                bool openRight = SymAt(cx + 1, cy) != SymPlatform;
                for (int lx = 0; lx < Tile; lx++)
                {
                    int x = cx * Tile + lx;
                    int top = cy * Tile;
                    int thickness = 12 + (int)Math.Round(2.0 * Math.Sin((x + Seed) / 11.0));
                    for (int dy = 0; dy < thickness; dy++)
                    {
                        double hash = H01(x, top + dy, Seed + 91);
                        int index;
                        if (dy < 3) index = hash > 0.5 ? AshBase + 2 : AshBase + 1;
                        else if (dy < thickness - 3) index = hash > 0.7 ? 6 : 5;
                        else index = hash > 0.6 ? 2 : 1;
                        Put(Front, x, top + dy,
                            index >= AshBase ? Pal[index] : Rock(index));
                    }
                    if ((openLeft && lx < 2) || (openRight && lx >= Tile - 2))
                    {
                        int trim = (openLeft && lx == 0) || (openRight && lx == Tile - 1) ? 4 : 2;
                        for (int dy = thickness - trim; dy < thickness; dy++)
                            Put(Front, x, top + dy, 0);
                    }
                }
            }
    }

    public static void PaintFrontSilhouette()
    {
        for (int cy = 0; cy < MapH; cy++)
            for (int cx = 0; cx < MapW; cx++)
            {
                byte symbol = SymAt(cx, cy);
                bool platform = symbol == SymPlatform;
                if (!IsTerrain(symbol) && !platform) continue;
                bool top = platform || !IsTerrain(SymAt(cx, cy - 1));
                bool bottom = platform || !IsTerrain(SymAt(cx, cy + 1));

                // Reborde de ceniza acumulada sobre la linea de colision.
                if (top && !platform && SymAt(cx, cy - 1) == SymAir)
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        double scallop = Noise(x / 10.0, 2.5, Seed + 131);
                        double bank = Noise(x / 31.0, 8.5, Seed + 133);
                        int lift = Clamp((int)Math.Round(-0.2 + 2.4 * scallop + 1.8 * bank), 0, 4);
                        for (int dy = 1; dy <= lift; dy++)
                            Put(Front, x, cy * Tile - dy,
                                dy == lift ? Ash(1) : Ash(2));
                    }

                // Goterones de lava solidificada bajo cada saliente.
                if (bottom)
                {
                    int baseY = platform ? cy * Tile + 11 : cy * Tile + Tile;
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        if (!platform && Depth[Math.Min(H - 1, Math.Max(0, baseY - 1)) * W + x] < 10) continue;
                        if (H01(x, baseY, Seed + 109) < (platform ? 0.82 : 0.88)) continue;
                        if (!platform && SymAtPixel(x, baseY) != SymAir) continue;
                        Drip(x, baseY, 3 + (int)(8.99 * H01(baseY, x, Seed + 113)));
                    }
                }
            }
    }

    public static void PaintFrontCrown()
    {
        for (int cy = 0; cy < MapH; cy++)
            for (int cx = 0; cx < MapW; cx++)
            {
                if (SymAt(cx, cy) != SymPlatform) continue;
                for (int lx = 0; lx < Tile; lx++)
                {
                    int x = cx * Tile + lx;
                    int crown = 3 + (int)Math.Round(Math.Sin((x + Seed * 5) / 9.0));
                    for (int dy = 0; dy < crown; dy++)
                        Put(Front, x, cy * Tile + dy,
                            H01(x, dy, Seed + 127) > 0.42 ? Ash(2) : Ash(1));
                }
            }
    }

    public const int MarkerSkirt = 6;

    public static void ClearMarkers()
    {
        for (int cy = 0; cy < MapH; cy++)
            for (int cx = 0; cx < MapW; cx++)
            {
                byte symbol = SymAt(cx, cy);
                // La lava la dibuja la capa de tiles animados: nada authored puede
                // invadirla o se veria un parche quieto sobre una colada que fluye.
                if (symbol != SymMarker && symbol != SymLava) continue;
                byte below = SymAt(cx, cy + 1);
                bool grounded = symbol == SymMarker
                    && (IsTerrain(below) || below == SymPlatform);
                int limit = grounded ? Tile - MarkerSkirt : Tile;
                for (int ly = 0; ly < limit; ly++)
                    for (int lx = 0; lx < Tile; lx++)
                        Put(Front, cx * Tile + lx, cy * Tile + ly, 0);
            }
    }

    public static string Validate()
    {
        var colors = new System.Collections.Generic.HashSet<int>();
        TerrainPixels = 0; FrontPixels = 0;
        for (int cy = 0; cy < MapH; cy++)
            for (int cx = 0; cx < MapW; cx++)
            {
                byte symbol = SymAt(cx, cy);
                bool solid = IsTerrain(symbol);
                byte under = SymAt(cx, cy + 1);
                int markerLimit = (IsTerrain(under) || under == SymPlatform)
                    ? Tile - MarkerSkirt : Tile;
                int platformColumns = 0;
                for (int lx = 0; lx < Tile; lx++)
                {
                    bool columnVisible = false;
                    for (int ly = 0; ly < Tile; ly++)
                    {
                        int x = cx * Tile + lx, y = cy * Tile + ly;
                        int i = y * W + x;
                        int ta = (Terrain[i] >> 24) & 255;
                        int fa = (Front[i] >> 24) & 255;
                        if (ta != 0 && ta != 255)
                            return string.Format("alfa suavizado en terrain ({0},{1})", x, y);
                        if (fa != 0 && fa != 255)
                            return string.Format("alfa suavizado en foreground ({0},{1})", x, y);
                        if (solid)
                        {
                            if (ta != 255)
                                return string.Format("terreno transparente en celda ({0},{1})", cx, cy);
                            TerrainPixels++;
                            if ((lx % 4) == 0 && (ly % 4) == 0) colors.Add(Terrain[i]);
                        }
                        else if (ta != 0)
                        {
                            return string.Format("terrain pinta fuera de #/S en ({0},{1}) simbolo {2}", x, y, symbol);
                        }
                        if (fa > 0)
                        {
                            FrontPixels++;
                            if (symbol == SymLava)
                                return string.Format("foreground invade lava en celda ({0},{1})", cx, cy);
                            if (symbol == SymMarker && ly < markerLimit)
                                return string.Format("foreground invade marcador ({0},{1}) fila {2}", cx, cy, ly);
                            if (ly < 6) columnVisible = true;
                        }
                    }
                    if (symbol == SymPlatform && columnVisible) platformColumns++;
                }
                if (symbol == SymPlatform && platformColumns != Tile)
                    return string.Format("plataforma incompleta en ({0},{1}): {2}/32", cx, cy, platformColumns);
            }
        if (TerrainPixels == 0 || FrontPixels == 0) return "una capa quedo vacia";
        SampledColors = colors.Count;
        if (SampledColors < 24)
            return string.Format("paleta insuficiente: {0} colores", SampledColors);
        return string.Empty;
    }
}
