// Nucleo raster del Mundo 2. Compilado en memoria por tools/gen_world2_art.ps1.
//
// POR QUE EXISTE ESTE ARCHIVO EN C# Y NO EN POWERSHELL.
//
// El generador del bosque pinta pixel a pixel desde PowerShell y funciona porque su
// material se resuelve con lineas y rectangulos de GDI+. El hielo necesita lo
// contrario: un MATERIAL CONTINUO evaluado en cada pixel (celdas de hielo, vetas,
// facetas, gemas y graduacion por profundidad). Medido en esta maquina, un bucle
// PowerShell de un millon de iteraciones triviales no termina en cinco minutos; el
// mismo bucle aqui tarda centesimas. Sin esto, o el material es pobre o el horneado
// de los diez mapas dura horas.
//
// El contrato no cambia: mismas semillas, misma aritmetica entera, mismo resultado
// byte a byte en cada ejecucion. La rejilla ASCII sigue siendo la unica autoridad de
// colision y este codigo NUNCA pinta terreno fuera de las celdas '#' y 'S'.
using System;
using System.Text;

public static class IceRaster
{
    public const int Tile = 32;

    // Codigos de simbolo. El generador traduce el mapa ASCII a estos valores.
    public const byte SymAir = 0;
    public const byte SymIce = 1;      // '#'
    public const byte SymRock = 2;     // 'S'
    public const byte SymPlatform = 3; // '='
    public const byte SymMarker = 4;   // cualquier entidad, pickup o peligro

    // Indices de paleta. El orden 0..11 es una rampa monotona de oscuro a claro, lo
    // que permite sumar y restar pasos de tono sin tablas intermedias.
    public const int Ink = 0, Void = 1, Navy = 2, Deep = 3, Shadow = 4, IceDark = 5;
    public const int IceMid = 6, IceLight = 7, Cyan = 8, Pale = 9;
    public const int SnowShade = 10, Snow = 11;
    public const int RockDark = 12, Rock = 13, RockMid = 14;
    public const int VioletDark = 15, Violet = 16, VioletLight = 17;

    static readonly int[] IceRamp = { Void, Navy, Deep, Shadow, IceDark, IceMid, IceLight, Cyan, Pale };
    static readonly int[] RockRamp = { Ink, RockDark, Navy, Rock, RockMid, Shadow, IceDark, IceMid, IceLight };

    public static int W, H, MapW, MapH, Seed;
    public static byte[] Sym;
    public static int[] Pal;
    public static int[] Terrain;
    public static int[] Front;
    public static int[] Depth;
    public static byte[] Protect;

    // Estadisticas publicadas para el informe del generador.
    public static double Ratio64, Ratio128;
    public static long GradedPixels, ProtectedPixels, TerrainPixels, FrontPixels;
    public static int SampledColors;

    // -----------------------------------------------------------------------
    // Configuracion y utilidades
    // -----------------------------------------------------------------------

    public static void Configure(int w, int h, int mapW, int mapH,
        byte[] sym, int[] pal, int seed)
    {
        W = w; H = h; MapW = mapW; MapH = mapH; Sym = sym; Pal = pal; Seed = seed;
        Terrain = new int[w * h];
        Front = new int[w * h];
        Depth = new int[w * h];
        Protect = new byte[w * h];
        Ratio64 = double.NaN; Ratio128 = double.NaN;
        GradedPixels = 0; ProtectedPixels = 0; TerrainPixels = 0; FrontPixels = 0;
        SampledColors = 0;
    }

    static byte SymAt(int cx, int cy)
    {
        if (cx < 0 || cy < 0 || cx >= MapW || cy >= MapH) return SymAir;
        return Sym[cy * MapW + cx];
    }

    static bool IsTerrain(byte s) { return s == SymIce || s == SymRock; }

    static byte SymAtPixel(int x, int y)
    {
        if (x < 0 || y < 0 || x >= W || y >= H) return SymAir;
        return SymAt(x / Tile, y / Tile);
    }

    static bool TerrainPixel(int x, int y) { return IsTerrain(SymAtPixel(x, y)); }

    // Hash entero estable: identico al usado por los generadores del Mundo 1.
    static double H01(int x, int y, int s)
    {
        long n = ((long)x * 374761393L + (long)y * 668265263L + (long)s * 1442695040L) & 0x7FFFFFFFL;
        n = ((n ^ (n >> 13)) * 1274126177L) & 0x7FFFFFFFL;
        n = (n ^ (n >> 16)) & 0x7FFFFFFFL;
        return (n % 10000) / 10000.0;
    }

    // Ruido de valor con interpolacion hermite. Produce manchas, no television sin
    // senal: es lo que hace que el hielo tenga regiones claras y oscuras legibles.
    static double Noise(double fx, double fy, int s)
    {
        int x0 = (int)Math.Floor(fx), y0 = (int)Math.Floor(fy);
        double tx = fx - x0, ty = fy - y0;
        tx = tx * tx * (3.0 - 2.0 * tx);
        ty = ty * ty * (3.0 - 2.0 * ty);
        double v00 = H01(x0, y0, s), v10 = H01(x0 + 1, y0, s);
        double v01 = H01(x0, y0 + 1, s), v11 = H01(x0 + 1, y0 + 1, s);
        double a = v00 + (v10 - v00) * tx;
        double b = v01 + (v11 - v01) * tx;
        return a + (b - a) * ty;
    }

    // Tramado ordenado 4x4. El tramado aleatorio es ruido; el ordenado es textura.
    // Es la diferencia entre una transicion nieve/hielo que parece estatica y una
    // que parece material.
    static readonly int[] BayerMatrix = {
        0, 8, 2, 10,
        12, 4, 14, 6,
        3, 11, 1, 9,
        15, 7, 13, 5
    };

    static double BayerT(int x, int y)
    {
        int mx = ((x % 4) + 4) % 4;
        int my = ((y % 4) + 4) % 4;
        return (BayerMatrix[my * 4 + mx] + 0.5) / 16.0;
    }

    static int Argb(int index)
    {
        if (index < 0) index = 0;
        if (index >= Pal.Length) index = Pal.Length - 1;
        return Pal[index];
    }

    static int Clamp(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }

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

    static int Scale(int argb, double factor)
    {
        int a = (argb >> 24) & 255;
        int r = Clamp((int)Math.Round(((argb >> 16) & 255) * factor), 0, 255);
        int g = Clamp((int)Math.Round(((argb >> 8) & 255) * factor), 0, 255);
        int b = Clamp((int)Math.Round((argb & 255) * factor), 0, 255);
        return (a << 24) | (r << 16) | (g << 8) | b;
    }

    static int Mix(int argb, int target, double t)
    {
        int a = (argb >> 24) & 255;
        int r = (int)Math.Round(((argb >> 16) & 255) * (1.0 - t) + ((target >> 16) & 255) * t);
        int g = (int)Math.Round(((argb >> 8) & 255) * (1.0 - t) + ((target >> 8) & 255) * t);
        int b = (int)Math.Round((argb & 255) * (1.0 - t) + (target & 255) * t);
        return (a << 24) | (Clamp(r, 0, 255) << 16) | (Clamp(g, 0, 255) << 8) | Clamp(b, 0, 255);
    }

    static double Luma(int argb)
    {
        return 0.2126 * ((argb >> 16) & 255) + 0.7152 * ((argb >> 8) & 255) + 0.0722 * (argb & 255);
    }

    // -----------------------------------------------------------------------
    // Profundidad
    // -----------------------------------------------------------------------

    // Profundidad en pixeles bajo la primera fila solida de cada masa vertical. Un
    // cambio de hielo a roca no la reinicia: las dos se leen como una geologia.
    public static void BuildDepth()
    {
        for (int i = 0; i < Depth.Length; i++) Depth[i] = -1;
        for (int x = 0; x < W; x++)
        {
            int top = -1;
            for (int y = 0; y < H; y++)
            {
                if (!TerrainPixel(x, y)) { top = -1; continue; }
                if (top < 0) top = y;
                Depth[y * W + x] = y - top;
            }
        }
    }

    // -----------------------------------------------------------------------
    // Material continuo
    // -----------------------------------------------------------------------

    // Celda de hielo mas cercana. `rim` es la distancia entre la primera y la segunda
    // semilla: cerca de cero significa frontera entre bloques, que es donde el arte
    // de referencia dibuja sus vetas blancas.
    static void Cobble(int x, int y, int grid, int s,
        out double rim, out double tone, out int siteX, out int siteY, out double variant)
    {
        int gx = (int)Math.Floor(x / (double)grid);
        int gy = (int)Math.Floor(y / (double)grid);
        double f1 = double.MaxValue, f2 = double.MaxValue;
        int bx = 0, by = 0; double bt = 0.0, bv = 0.0;
        for (int dy = -1; dy <= 1; dy++)
        {
            for (int dx = -1; dx <= 1; dx++)
            {
                int cx = gx + dx, cy = gy + dy;
                double px = cx * grid + 2.0 + H01(cx, cy, s) * (grid - 4);
                double py = cy * grid + 2.0 + H01(cx, cy, s + 7) * (grid - 4);
                double ddx = px - x, ddy = py - y;
                double d = Math.Sqrt(ddx * ddx + ddy * ddy);
                if (d < f1)
                {
                    f2 = f1; f1 = d;
                    bx = (int)px; by = (int)py;
                    bt = H01(cx, cy, s + 13); bv = H01(cx, cy, s + 29);
                }
                else if (d < f2) f2 = d;
            }
        }
        rim = f2 - f1; tone = bt; siteX = bx; siteY = by; variant = bv;
    }

    // Rellena cada pixel de '#' y 'S' con el material del bioma. No hay relleno plano
    // en ningun punto: hasta el hueco mas pequeno entre macroformas tiene bloques,
    // vetas y grano propios, y todos ellos nacen de coordenadas globales.
    public static void PaintMass()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
            for (int cx = 0; cx < MapW; cx++)
            {
                byte symbol = SymAt(cx, cy);
                if (!IsTerrain(symbol)) continue;
                bool rock = symbol == SymRock;
                int grid = rock ? 19 : 13;
                int siteSeed = Seed + (rock ? 101 : 53);
                int[] ramp = rock ? RockRamp : IceRamp;
                int center = rock ? 3 : 4;

                for (int ly = 0; ly < Tile; ly++)
                {
                    int y = cy * Tile + ly;
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        double rim, tone, variant; int sx, sy;
                        Cobble(x, y, grid, siteSeed, out rim, out tone, out sx, out sy, out variant);

                        // Bandas geologicas anchas: una sola onda para toda la columna
                        // del mundo, de modo que los estratos cruzan celdas y niveles
                        // de terreno sin reiniciarse cada 32 px.
                        double band = Noise(x / 41.0, y / 23.0, Seed + 11);
                        double grain = Noise(x / 9.0, y / 7.0, Seed + 23);

                        int index = center;
                        index += tone < 0.20 ? -1 : (tone < 0.58 ? 0 : (tone < 0.86 ? 1 : 2));
                        index += band < 0.33 ? -1 : (band > 0.71 ? 1 : 0);
                        if (grain > 0.82) index += 1;
                        else if (grain < 0.16) index -= 1;

                        // Faceta: dentro de cada bloque, la mitad superior izquierda
                        // recibe la luz de 45 grados que fija la guia de arte.
                        int fdx = x - sx, fdy = y - sy;
                        if (fdx + fdy < -3) index += 1;
                        else if (fdx + fdy > 4) index -= 1;

                        bool seam = rim < (rock ? 1.05 : 1.25);
                        if (seam)
                        {
                            // En hielo la frontera entre bloques es una vena clara; en
                            // roca congelada es una grieta oscura.
                            index = rock ? 1 : 8;
                        }
                        else if (rim < (rock ? 2.0 : 2.4) && fdx + fdy > 0)
                        {
                            index -= 1;
                        }

                        int argb = Argb(ramp[Clamp(index, 0, ramp.Length - 1)]);

                        // Gemas incrustadas. Son raras, nacen de la celda y no del
                        // pixel, y son las unicas que la graduacion protege.
                        if (!seam && variant > (rock ? 0.955 : 0.925))
                        {
                            int gdx = x - sx, gdy = y - sy;
                            int reach = 3 + (int)(2.99 * H01(sx, sy, Seed + 31));
                            int manhattan = Math.Abs(gdx) + Math.Abs(gdy);
                            if (manhattan <= reach)
                            {
                                bool violet = H01(sx, sy, Seed + 37) > 0.86;
                                int body = violet ? Violet : IceLight;
                                int lit = violet ? VioletLight : Pale;
                                int dark = violet ? VioletDark : Shadow;
                                if (manhattan == reach) argb = Argb(dark);
                                else if (gdx + gdy <= -reach / 2) argb = Argb(lit);
                                else if (manhattan <= 1) argb = Argb(violet ? VioletLight : Snow);
                                else argb = Argb(body);
                                Protect[y * W + x] = 1;
                            }
                        }

                        Terrain[y * W + x] = argb;
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------------
    // Remate de superficie
    // -----------------------------------------------------------------------

    // Dos frecuencias: el banco general y los festones. Una sola onda senoidal
    // producia una cinta blanca de canto recto, que es exactamente lo que el arte
    // de referencia no hace: alli la nieve se acumula a lomos y el hielo asoma.
    static int SnowHeight(int x)
    {
        double bank = Noise(x / 37.0, 1.5, Seed + 141);
        double scallop = Noise(x / 8.5, 6.5, Seed + 143);
        return Clamp((int)Math.Round(2.0 + 5.0 * bank + 3.5 * scallop), 3, 10);
    }

    // El limite inferior de la nieve no es una linea: es una franja donde la
    // probabilidad decae, de modo que hielo y nieve se engranan.
    //
    // La rampa importa tanto como la silueta. El blanco puro se reserva para las dos
    // primeras filas -la linea que se pisa- y el resto baja a nieve en sombra y a
    // hielo claro. Sin esa jerarquia el remate se lee como una franja quemada y el
    // material azul que hay debajo deja de contar.
    static void SnowColumn(int x, int top, int height, bool ragged)
    {
        // La rampa se expresa en fraccion de la columna, no en filas fijas: asi un
        // banco de tres pixeles y otro de diez recorren los mismos cuatro tonos y
        // ninguno degenera en un tramado a pelo desde la primera fila.
        int reach = ragged ? height + 2 : height;
        for (int dy = 0; dy < reach; dy++)
        {
            int y = top + dy;
            double threshold = BayerT(x, y);
            double f = dy / (double)Math.Max(1, height + 1);
            if (ragged && f > 0.80)
            {
                // Cola tramada corta: solo los ultimos pixeles ceden el sitio al
                // hielo. Al dejarlos SIN PINTAR asoma el material real de debajo.
                if (threshold < (f - 0.80) / 0.34) continue;
            }
            int index;
            if (f < 0.20) index = Snow;
            else if (f < 0.58) index = threshold < 0.14 ? Snow : SnowShade;
            else if (f < 0.82) index = Pale;
            else index = IceLight;
            Put(Terrain, x, y, Argb(index));
        }
    }

    // Manto de nieve completo. Va ANTES de las macroformas para que las cornisas
    // del atlas -que traen su propio remate- se apoyen sobre el y aporten variacion.
    // Si se pintara despues, los diez mapas se leerian como una cinta blanca lisa.
    public static void PaintSnowBed()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
            for (int cx = 0; cx < MapW; cx++)
            {
                if (!IsTerrain(SymAt(cx, cy))) continue;
                if (IsTerrain(SymAt(cx, cy - 1))) continue;
                for (int lx = 0; lx < Tile; lx++)
                {
                    int x = cx * Tile + lx;
                    SnowColumn(x, cy * Tile, SnowHeight(x), true);
                }
            }
        }
    }

    // Labio transitable y erosion lateral. Va DESPUES de las macroformas: la linea
    // que el jugador pisa no puede quedar sepultada bajo un calco de atlas, que es
    // justo el fallo que el generador del bosque documenta. Solo se reponen tres
    // pixeles, los justos para comunicar "aqui se anda" sin tapar el arte.
    public static void PaintSurfaceFinish()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
            for (int cx = 0; cx < MapW; cx++)
            {
                byte symbol = SymAt(cx, cy);
                if (!IsTerrain(symbol)) continue;
                bool exposedTop = !IsTerrain(SymAt(cx, cy - 1));
                bool exposedLeft = !IsTerrain(SymAt(cx - 1, cy));
                bool exposedRight = !IsTerrain(SymAt(cx + 1, cy));
                bool exposedBottom = !IsTerrain(SymAt(cx, cy + 1));

                if (exposedTop)
                {
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        int top = cy * Tile;
                        int lip = 2 + (int)(1.99 * H01(x, top, Seed + 63));
                        SnowColumn(x, top, lip, false);
                    }
                }

                // Los cantos verticales reciben luz por la izquierda y oclusion por la
                // derecha, con profundidad ondulada para que la arista de 32 px no se
                // lea como una linea trazada con regla.
                if (exposedLeft)
                {
                    for (int ly = 0; ly < Tile; ly++)
                    {
                        int y = cy * Tile + ly;
                        if (Depth[Math.Max(0, Math.Min(H - 1, y)) * W + Math.Min(W - 1, cx * Tile)] < 4) continue;
                        int reach = 1 + (int)(2.99 * Noise(y / 6.0, 0.5, Seed + 71));
                        for (int lx = 0; lx < reach; lx++)
                        {
                            int x = cx * Tile + lx;
                            int index = lx == 0 ? Pale : (lx == 1 ? IceLight : IceMid);
                            Put(Terrain, x, y, Argb(index));
                        }
                    }
                }
                if (exposedRight)
                {
                    for (int ly = 0; ly < Tile; ly++)
                    {
                        int y = cy * Tile + ly;
                        int reach = 2 + (int)(2.99 * Noise(y / 5.0, 9.5, Seed + 73));
                        for (int lx = 0; lx < reach; lx++)
                        {
                            int x = cx * Tile + (Tile - 1 - lx);
                            double factor = lx == 0 ? 0.52 : (lx == 1 ? 0.68 : 0.84);
                            Put(Terrain, x, y, Mix(Scale(Get(Terrain, x, y), factor), Argb(Navy), 0.18));
                        }
                    }
                }
                if (exposedBottom)
                {
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        int reach = 2 + (int)(2.99 * Noise(x / 7.0, 3.5, Seed + 79));
                        for (int ly = 0; ly < reach; ly++)
                        {
                            int y = cy * Tile + (Tile - 1 - ly);
                            if (Depth[y * W + x] < 6) continue;
                            double factor = ly == 0 ? 0.46 : (ly == 1 ? 0.62 : 0.8);
                            Put(Terrain, x, y, Mix(Scale(Get(Terrain, x, y), factor), Argb(Ink), 0.2));
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------------
    // Graduacion por profundidad
    // -----------------------------------------------------------------------

    static double GradeFactor(int depth)
    {
        if (depth <= 14) return 1.0;
        if (depth <= 64) return 1.0 - 0.27 * ((depth - 14) / 50.0);
        if (depth <= 128) return 0.73 - 0.18 * ((depth - 64) / 64.0);
        if (depth <= 224) return 0.55 - 0.07 * ((depth - 128) / 96.0);
        return 0.48;
    }

    static double GradeDesaturation(int depth)
    {
        if (depth <= 14) return 0.0;
        if (depth <= 64) return 0.18 * ((depth - 14) / 50.0);
        if (depth <= 128) return 0.18 + 0.16 * ((depth - 64) / 64.0);
        return Math.Min(0.42, 0.34 + 0.08 * ((depth - 128) / 96.0));
    }

    static double GradeTint(int depth)
    {
        if (depth <= 14) return 0.0;
        if (depth <= 64) return 0.10 * ((depth - 14) / 50.0);
        if (depth <= 128) return 0.10 + 0.12 * ((depth - 64) / 64.0);
        return Math.Min(0.30, 0.22 + 0.08 * ((depth - 128) / 96.0));
    }

    // Apaga la luz hacia el interior de la masa. Se aplica sobre TODO lo que ya hay
    // -material, macroformas y remates- para que el hielo profundo y el arte de atlas
    // pertenezcan a la misma iluminacion. Solo las gemas marcadas se resisten.
    public static void ApplyDepthGrade()
    {
        int iceTint = (255 << 24) | (24 << 16) | (45 << 8) | 70;
        int stoneTint = (255 << 24) | (41 << 16) | (45 << 8) | 62;
        double in64 = 0.0, out64 = 0.0, in128 = 0.0, out128 = 0.0;
        long count64 = 0, count128 = 0;

        for (int y = 0; y < H; y++)
        {
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                int depth = Depth[i];
                if (depth < 0) continue;
                if (depth <= 14) continue;
                int argb = Terrain[i];
                bool rock = SymAtPixel(x, y) == SymRock;
                int target = rock ? stoneTint : iceTint;

                double baseR = (argb >> 16) & 255, baseG = (argb >> 8) & 255, baseB = argb & 255;
                double input = 0.2126 * baseR + 0.7152 * baseG + 0.0722 * baseB;

                double factor = GradeFactor(depth);
                // Ondas de amplitud minima: evitan bandas planas sin anadir ruido.
                factor *= 1.0 + 0.012 * Math.Sin((x + Seed * 3) / 181.0)
                    + 0.008 * Math.Sin((y - Seed * 2) / 97.0);
                double desat = GradeDesaturation(depth);
                double tint = GradeTint(depth);

                bool violet = baseR >= baseG + 12 && baseB >= baseR + 8;
                if (Protect[i] != 0 || violet)
                {
                    factor = Math.Min(0.84, factor + 0.13);
                    desat *= 0.22; tint *= 0.28;
                    if (violet) target = Argb(VioletDark);
                    ProtectedPixels++;
                }

                double gray = input;
                double r = gray + (baseR - gray) * (1.0 - desat);
                double g = gray + (baseG - gray) * (1.0 - desat);
                double b = gray + (baseB - gray) * (1.0 - desat);
                r = (1.0 - tint) * r + tint * ((target >> 16) & 255);
                g = (1.0 - tint) * g + tint * ((target >> 8) & 255);
                b = (1.0 - tint) * b + tint * (target & 255);
                double mixed = 0.2126 * r + 0.7152 * g + 0.0722 * b;
                double wanted = input * factor;
                double scale = mixed > 0.001 ? wanted / mixed : 0.0;
                int rr = Clamp((int)Math.Round(r * scale), 0, 255);
                int gg = Clamp((int)Math.Round(g * scale), 0, 255);
                int bb = Clamp((int)Math.Round(b * scale), 0, 255);
                int graded = unchecked((int)0xFF000000) | (rr << 16) | (gg << 8) | bb;
                Terrain[i] = graded;

                double output = Luma(graded);
                if (depth >= 56 && depth <= 72) { in64 += input; out64 += output; count64++; }
                if (depth >= 120 && depth <= 136) { in128 += input; out128 += output; count128++; }
                GradedPixels++;
            }
        }

        Ratio64 = in64 > 0.0 ? out64 / in64 : double.NaN;
        Ratio128 = in128 > 0.0 ? out128 / in128 : double.NaN;
    }

    // -----------------------------------------------------------------------
    // Capa delantera
    // -----------------------------------------------------------------------

    static void Icicle(int x, int y, int length, int seedOffset)
    {
        int width = length >= 9 ? 2 : 1;
        for (int step = 0; step < length; step++)
        {
            double t = step / (double)Math.Max(1, length - 1);
            int half = t > 0.72 ? 0 : (width - 1);
            for (int dx = -half; dx <= half; dx++)
            {
                int index;
                if (step == 0) index = SnowShade;
                else if (t > 0.86) index = Snow;
                else if (dx < 0) index = Pale;
                else if (dx > 0) index = IceMid;
                else index = IceLight;
                Put(Front, x + dx, y + step, Argb(index));
            }
        }
        if (length > 5)
        {
            Put(Front, x, y + length, Argb(Cyan));
        }
    }

    // Cuerpo procedural de cada plataforma '='. Se pinta antes que el calco de atlas
    // para que ninguna plataforma pueda quedarse en el aire aunque falte una pieza.
    public static void PaintPlatformBody()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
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
                        int y = top + dy;
                        double hash = H01(x, y, Seed + 91);
                        int index;
                        if (dy < 4) index = hash > 0.5 ? Snow : SnowShade;
                        else if (dy < 6) index = hash > 0.45 ? Pale : IceLight;
                        else if (dy < thickness - 3) index = hash > 0.72 ? IceMid : IceDark;
                        else index = hash > 0.6 ? Shadow : Deep;
                        Put(Front, x, y, Argb(index));
                    }
                    // Los extremos se redondean para que una tira de plataformas no
                    // termine en un corte recto de 32 px.
                    if ((openLeft && lx < 2) || (openRight && lx >= Tile - 2))
                    {
                        int trim = (openLeft && lx == 0) || (openRight && lx == Tile - 1) ? 4 : 2;
                        for (int dy = thickness - trim; dy < thickness; dy++)
                        {
                            Put(Front, x, top + dy, 0);
                        }
                    }
                }
            }
        }
    }

    // Nieve colgante, costra lateral y carambanos. Es lo que rompe de verdad el
    // rectangulo: la colision sigue siendo la celda entera, pero su dibujo ya no
    // termina en una arista continua.
    public static void PaintFrontSilhouette()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
            for (int cx = 0; cx < MapW; cx++)
            {
                byte symbol = SymAt(cx, cy);
                bool platform = symbol == SymPlatform;
                if (!IsTerrain(symbol) && !platform) continue;

                bool exposedTop = platform || !IsTerrain(SymAt(cx, cy - 1));
                bool exposedLeft = !IsTerrain(SymAt(cx - 1, cy)) && !platform;
                bool exposedRight = !IsTerrain(SymAt(cx + 1, cy)) && !platform;
                bool exposedBottom = platform || !IsTerrain(SymAt(cx, cy + 1));

                // Banco de nieve por encima de la linea de colision. Es continuo a
                // proposito: una fila de trazos sueltos parece suciedad, un banco
                // ondulado con ventisqueros ocasionales parece nieve acumulada y de
                // paso deja de verse la arista recta de la celda.
                if (exposedTop && !platform && SymAt(cx, cy - 1) != SymPlatform)
                {
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        int top = cy * Tile;
                        // La silueta hace TODO el trabajo. La primera version
                        // deshilachaba la cresta con un hash por pixel y el resultado
                        // era una linea recta con estatica encima: ruido, no textura.
                        // Dos octavas de duna dan un perfil solido y ondulado, que es
                        // lo que se lee como nieve acumulada.
                        double dune = Noise(x / 43.0, 8.5, Seed + 133);
                        double scallop = Noise(x / 11.0, 2.5, Seed + 131);
                        int lift = Clamp(
                            (int)Math.Round(-0.6 + 5.4 * dune + 3.8 * scallop), 1, 8);
                        for (int dy = 1; dy <= lift; dy++)
                        {
                            // Masa limpia: la cresta ya es irregular por su silueta y
                            // salpicarla de tonos solo la ensucia. La fila 1 tampoco
                            // puede llevar tono propio: como el banco nunca falta,
                            // dibujaba un filete continuo de un pixel sobre TODO el
                            // suelo del mundo, que se leia como un contorno.
                            int index = dy == lift ? SnowShade : Snow;
                            Put(Front, x, top - dy, Argb(index));
                        }
                    }
                }

                // Costra de hielo pegada a las paredes verticales.
                if (exposedLeft || exposedRight)
                {
                    int direction = exposedLeft ? -1 : 1;
                    int edgeX = exposedLeft ? cx * Tile : cx * Tile + Tile - 1;
                    for (int ly = 0; ly < Tile; ly++)
                    {
                        int y = cy * Tile + ly;
                        if (Depth[Math.Min(H - 1, Math.Max(0, y)) * W + Math.Min(W - 1, Math.Max(0, edgeX))] < 5) continue;
                        double crust = Noise(y / 8.0, exposedLeft ? 1.5 : 7.5, Seed + 103);
                        if (crust < 0.46) continue;
                        int reach = 1 + (int)(2.0 * (crust - 0.46) / 0.54);
                        for (int step = 1; step <= reach; step++)
                        {
                            int x = edgeX + direction * step;
                            if (SymAtPixel(x, y) != SymAir) continue;
                            int index = step == reach ? SnowShade : (exposedLeft ? Pale : IceMid);
                            Put(Front, x, y, Argb(index));
                        }
                    }
                }

                // Carambanos bajo cualquier saliente, incluidas las plataformas.
                if (exposedBottom)
                {
                    int baseY = cy * Tile + Tile;
                    if (platform)
                    {
                        baseY = cy * Tile + 11;
                    }
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        int x = cx * Tile + lx;
                        if (!platform && Depth[Math.Min(H - 1, Math.Max(0, baseY - 1)) * W + x] < 10) continue;
                        double hash = H01(x, baseY, Seed + 109);
                        if (hash < (platform ? 0.80 : 0.86)) continue;
                        int length = 3 + (int)(9.99 * H01(baseY, x, Seed + 113));
                        if (SymAtPixel(x, baseY) != SymAir && !platform) continue;
                        Icicle(x, baseY, length, Seed + 117);
                    }
                }
            }
        }
    }

    // Corona final de nieve sobre las plataformas y sobre el labio del terreno. Se
    // aplica al final para que ningun calco de atlas pueda dejar una columna sin
    // dibujo justo donde el jugador apoya el pie.
    public static void PaintFrontCrown()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
            for (int cx = 0; cx < MapW; cx++)
            {
                if (SymAt(cx, cy) != SymPlatform) continue;
                for (int lx = 0; lx < Tile; lx++)
                {
                    int x = cx * Tile + lx;
                    int top = cy * Tile;
                    int crown = 3 + (int)Math.Round(1.0 * Math.Sin((x + Seed * 5) / 9.0));
                    for (int dy = 0; dy < crown; dy++)
                    {
                        double hash = H01(x, top + dy, Seed + 127);
                        int index = dy == 0 ? Snow : (hash > 0.42 ? Snow : SnowShade);
                        Put(Front, x, top + dy, Argb(index));
                    }
                }
            }
        }
    }

    // Altura del zocalo que la capa delantera puede conservar dentro de la celda de
    // un marcador. Ver `ClearMarkers`.
    public const int MarkerSkirt = 6;

    // La capa delantera no puede invadir la celda de una entidad, un pickup ni un
    // peligro: ahi la lectura de juego manda sobre la decoracion.
    //
    // CON UNA EXCEPCION MEDIDA. La regla original vaciaba la celda entera, y como
    // casi todos los marcadores flotan justo encima del suelo, cada moneda abria un
    // hueco de 32 px en el banco de nieve: la superficie volvia a mostrar el canto
    // recto de la rejilla cada pocos metros. Se conservan los seis pixeles inferiores
    // -y solo cuando debajo hay suelo real-, que es donde vive el banco y donde
    // ningun sprite de pickup dibuja. El resto de la celda sigue intocable.
    public static void ClearMarkers()
    {
        for (int cy = 0; cy < MapH; cy++)
        {
            for (int cx = 0; cx < MapW; cx++)
            {
                if (SymAt(cx, cy) != SymMarker) continue;
                byte below = SymAt(cx, cy + 1);
                bool grounded = IsTerrain(below) || below == SymPlatform;
                int limit = grounded ? Tile - MarkerSkirt : Tile;
                for (int ly = 0; ly < limit; ly++)
                {
                    int y = cy * Tile + ly;
                    for (int lx = 0; lx < Tile; lx++)
                    {
                        Put(Front, cx * Tile + lx, y, 0);
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------------
    // Validacion
    // -----------------------------------------------------------------------

    // Devuelve cadena vacia si el bundle cumple el contrato. Es la misma comprobacion
    // que hace la sonda de Godot, ejecutada aqui para no publicar nunca un PNG roto.
    public static string Validate()
    {
        var colors = new System.Collections.Generic.HashSet<int>();
        TerrainPixels = 0; FrontPixels = 0;
        for (int cy = 0; cy < MapH; cy++)
        {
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
                                return string.Format("terreno transparente en celda ({0},{1}) pixel ({2},{3})", cx, cy, x, y);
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
                            if (symbol == SymMarker && ly < markerLimit)
                                return string.Format("foreground invade marcador en celda ({0},{1}) fila {2}", cx, cy, ly);
                            if (ly < 6) columnVisible = true;
                        }
                    }
                    if (symbol == SymPlatform && columnVisible) platformColumns++;
                }
                if (symbol == SymPlatform && platformColumns != Tile)
                    return string.Format("plataforma incompleta en celda ({0},{1}): {2}/32", cx, cy, platformColumns);
            }
        }
        if (TerrainPixels == 0 || FrontPixels == 0) return "una capa quedo vacia";
        SampledColors = colors.Count;
        if (SampledColors < 24)
            return string.Format("paleta insuficiente: {0} colores muestreados", SampledColors);
        return string.Empty;
    }
}
