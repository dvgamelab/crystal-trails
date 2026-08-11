// Fondo del Mundo 3: panorama de caldera y planos de parallax.
//
// Es el hermano de `world2_backdrop.cs` y comparte sus pases de silueta, pero anade
// lo que el hielo no necesitaba: un PANORAMA pintado. En el hielo el panorama vino de
// un generador de imagenes; aqui se dibuja, igual que las hojas de atlas.
//
// Se mantiene separado del kernel del Mundo 2 a proposito. Los generadores de arte de
// este proyecto son por bioma y versionados: `gen_world1_art`, `gen_world2_art` y
// `gen_world3_art` conviven con formas parecidas porque cada uno debe poder
// modificarse sin arriesgar el arte ya aprobado de los otros.
using System;

public static class VolcanoBackdrop
{
    public static int[] Buf;
    public static int W, H, Seed;

    static readonly int[] Bayer = {
        0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5
    };

    public static void Configure(int[] buffer, int w, int h, int seed)
    {
        Buf = buffer; W = w; H = h; Seed = seed;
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

    // Ruido PERIODICO en X: el panorama tiene que poder recorrerse sin que se note
    // donde empieza, y los planos deben cerrar consigo mismos.
    static double Noise(double fx, double fy, int s, int periodX)
    {
        int x0 = (int)Math.Floor(fx), y0 = (int)Math.Floor(fy);
        double tx = fx - x0, ty = fy - y0;
        tx = tx * tx * (3.0 - 2.0 * tx); ty = ty * ty * (3.0 - 2.0 * ty);
        int wx0 = Wrap(x0, periodX), wx1 = Wrap(x0 + 1, periodX);
        double v00 = H01(wx0, y0, s), v10 = H01(wx1, y0, s);
        double v01 = H01(wx0, y0 + 1, s), v11 = H01(wx1, y0 + 1, s);
        double a = v00 + (v10 - v00) * tx, b = v01 + (v11 - v01) * tx;
        return a + (b - a) * ty;
    }

    static int Wrap(int i, int period)
    {
        if (period <= 0) return i;
        return ((i % period) + period) % period;
    }

    static int Clamp(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }

    static int Argb(int r, int g, int b)
    {
        return unchecked((int)0xFF000000) | (Clamp(r, 0, 255) << 16)
            | (Clamp(g, 0, 255) << 8) | Clamp(b, 0, 255);
    }

    static int Lerp(int a, int b, double t)
    {
        int ar = (a >> 16) & 255, ag = (a >> 8) & 255, ab = a & 255;
        int br = (b >> 16) & 255, bg = (b >> 8) & 255, bb = b & 255;
        return Argb((int)Math.Round(ar + (br - ar) * t),
            (int)Math.Round(ag + (bg - ag) * t),
            (int)Math.Round(ab + (bb - ab) * t));
    }

    static void Put(int x, int y, int argb)
    {
        if (x < 0 || y < 0 || x >= W || y >= H) return;
        Buf[y * W + x] = argb;
    }

    static int Get(int x, int y)
    {
        if (x < 0 || y < 0 || x >= W || y >= H) return 0;
        return Buf[y * W + x];
    }

    /// Panorama de caldera nocturna.
    ///
    /// El reparto de valor es deliberado: el cielo se queda OSCURO y el unico calor
    /// vive pegado al horizonte, donde respira la caldera. Si el resplandor subiera
    /// por todo el cielo, la pantalla entera seria naranja y la regla del bioma —si
    /// algo es naranja, mata— dejaria de significar nada.
    public static void PaintSky(int[] skyRamp, int[] emberRamp, double horizon)
    {
        int horizonY = (int)(H * horizon);
        for (int y = 0; y < H; y++)
        {
            double t = y / (double)Math.Max(1, H - 1);
            // Rampa vertical del cielo, con tramado ordenado entre tonos contiguos.
            double scaled = t * (skyRamp.Length - 1);
            int band = Clamp((int)Math.Floor(scaled), 0, skyRamp.Length - 2);
            double frac = scaled - band;
            for (int x = 0; x < W; x++)
            {
                int argb = BayerT(x, y) < frac ? skyRamp[band + 1] : skyRamp[band];

                // Nubes de ceniza: manchas anchas y planas, mas densas abajo.
                double cloud = 0.62 * Noise(x / 61.0, y / 17.0, Seed + 11, W / 61 + 1)
                    + 0.38 * Noise(x / 23.0, y / 9.0, Seed + 13, W / 23 + 1);
                double cloudBias = 0.52 + 0.30 * (1.0 - Math.Abs(t - 0.42) * 2.0);
                if (cloud > cloudBias)
                {
                    double density = Math.Min(1.0, (cloud - cloudBias) * 3.4);
                    if (BayerT(x, y) < density * 0.85)
                        argb = Lerp(argb, skyRamp[Math.Min(skyRamp.Length - 1, band + 2)],
                            0.55 * density);
                }

                // Resplandor de la caldera: se apaga con la distancia al horizonte.
                int distance = Math.Abs(y - horizonY);
                double glow = 1.0 - distance / (H * 0.46);
                if (glow > 0.0)
                {
                    double breathe = 0.72 + 0.28 * Noise(x / 47.0, 2.5, Seed + 17, W / 47 + 1);
                    double heat = glow * glow * breathe;
                    if (BayerT(x, y) < heat * 0.9)
                        argb = Lerp(argb, emberRamp[heat > 0.62 ? 2 : (heat > 0.34 ? 1 : 0)],
                            0.28 + 0.42 * heat);
                }

                Put(x, y, argb);
            }
        }

        PaintEmbers(emberRamp, horizonY);
    }

    /// Pavesas.
    ///
    /// LA PRIMERA VERSION ERA UN CAMPO DE ESTRELLAS. Sembraba un pixel suelto cada
    /// mil, con probabilidad IGUAL en todo el plano: puntos aislados repartidos de
    /// forma uniforme sobre un cielo oscuro son, literalmente, la definicion de un
    /// cielo estrellado. Se vio en la captura y ya no habia forma de no verlo.
    ///
    /// Una pavesa se distingue de una estrella en tres cosas, y hacen falta las tres:
    /// SUBE -es un trazo vertical, no un punto-, VIENE DE ALGUN SITIO -sale del
    /// horizonte y se apaga al subir, no aparece a media altura- y se AGRUPA en
    /// corrientes, porque las arrastra el aire caliente y el aire caliente no es
    /// uniforme. Aqui la densidad cae con la altura y ademas se modula con una banda
    /// de ruido horizontal, asi que hay tramos de cielo limpio entre columnas.
    static void PaintEmbers(int[] emberRamp, int horizonY)
    {
        // Alcance corto. La segunda version llegaba hasta el 62 % de la altura y
        // ademas sumaba una probabilidad CONSTANTE de 0,0016 en todo el plano: ese
        // termino fijo, repartido por 840x223 px, son ~300 puntos sueltos en el cielo
        // alto, o sea el campo de estrellas otra vez con otro color. Una pavesa no
        // llega arriba: se apaga.
        int top = Math.Max(0, horizonY - (int)(H * 0.30));
        for (int y = top; y < horizonY; y++)
        {
            double rise = (horizonY - y) / (double)Math.Max(1, horizonY - top);
            // Cae rapido: la mayoria se apaga en el primer tercio.
            double density = (1.0 - rise) * (1.0 - rise) * (1.0 - rise);
            for (int x = 0; x < W; x++)
            {
                // Corrientes estrechas: solo un tercio de las columnas arrastra nada,
                // asi que quedan tramos francamente vacios entre penachos.
                double draft = Noise(x / 29.0, 4.5, Seed + 37, W / 29 + 1);
                if (draft < 0.66) continue;
                double chance = 0.0115 * density * (draft - 0.66) / 0.34;
                if (H01(x, y, Seed + 31) > chance) continue;
                // Trazo, no punto: dos o tres pixeles de estela hacia arriba.
                int length = 2 + (H01(x, y, Seed + 39) > 0.62 ? 1 : 0);
                for (int i = 0; i < length; i++)
                {
                    int index = i == 0 ? 3 : (i == 1 ? 2 : 1);
                    Put(x, y - i, emberRamp[index]);
                }
            }
        }
    }

    /// Cono lejano con su columna eruptiva, dibujado directamente sobre el panorama.
    public static void PaintCone(int centerX, int baseY, int halfWidth, int height,
        int[] ramp, int[] emberRamp)
    {
        for (int y = baseY - height; y <= baseY; y++)
        {
            double t = (baseY - y) / (double)Math.Max(1, height);
            // Ladera quebrada: la silueta no puede ser dos rectas.
            int span = (int)(halfWidth * (1.0 - t * 0.86));
            int jag = (int)(6 * Noise(y / 7.0, 1.5, Seed + 41, 0));
            for (int x = centerX - span - jag; x <= centerX + span + jag; x++)
            {
                double side = (x - centerX) / (double)Math.Max(1, span + jag);
                int index = side < -0.2 ? 2 : (side > 0.45 ? 0 : 1);
                Put(x, y, ramp[Clamp(index, 0, ramp.Length - 1)]);
            }
        }
        // Boca encendida.
        //
        // ERA UNA TABLA CLAVADA EN LA CUMBRE. La primera version pintaba un rectangulo
        // macizo del tono mas claro, de 33x4 px en el cono grande: sobre una silueta
        // negra eso no se lee como un crater incandescente, se lee como un tablon
        // apoyado encima de la montana. Ahora es un resplandor: se estrecha hacia
        // arriba, se apaga hacia los bordes y se tama contra la roca, que es como se
        // ve un agujero encendido y no una pieza pegada.
        int mouth = (int)(halfWidth * 0.16);
        for (int y = baseY - height - 2; y <= baseY - height + 2; y++)
        {
            double vertical = 1.0 - Math.Abs(y - (baseY - height)) / 3.0;
            if (vertical <= 0.0) continue;
            for (int x = centerX - mouth; x <= centerX + mouth; x++)
            {
                double lateral = 1.0 - Math.Abs(x - centerX) / (double)Math.Max(1, mouth);
                double heat = vertical * (0.35 + 0.65 * lateral);
                if (BayerT(x, y) > heat) continue;
                Put(x, y, emberRamp[heat > 0.72 ? 3 : (heat > 0.42 ? 2 : 1)]);
            }
        }

        // COLADAS POR LA LADERA. Sin esto el cono es un triangulo negro con una raya
        // amarilla arriba, que es la silueta de una montana cualquiera de noche. Un
        // hilo de lava bajando es lo unico que dice "volcan" sin ayuda del contexto,
        // y ademas ata el fondo con la mecanica: lo que mata en primer plano es lo
        // mismo que se ve correr al fondo.
        PaintRunnels(centerX, baseY, halfWidth, height, emberRamp);
        for (int y = baseY - height - 2; y > baseY - height - 46; y--)
        {
            double t = (baseY - height - y) / 46.0;
            int spread = (int)(mouth + t * halfWidth * 0.55);
            for (int x = centerX - spread; x <= centerX + spread; x++)
            {
                if (BayerT(x, y) > (1.0 - t) * 0.42) continue;
                Put(x, y, Lerp(Get(x, y), emberRamp[1], 0.5 * (1.0 - t)));
            }
        }
    }

    /// Hilos de lava bajando desde la boca. Se desvian con ruido y se apagan antes de
    /// llegar a la base: una colada que llega entera hasta abajo se lee como un poste.
    static void PaintRunnels(int centerX, int baseY, int halfWidth, int height,
        int[] emberRamp)
    {
        int count = 2 + (H01(centerX, baseY, Seed + 61) > 0.5 ? 1 : 0);
        for (int r = 0; r < count; r++)
        {
            double drift = (H01(centerX + r * 37, baseY, Seed + 67) - 0.5) * 2.0;
            double reach = 0.45 + 0.42 * H01(centerX + r * 53, baseY, Seed + 71);
            double x = centerX + drift * halfWidth * 0.10;
            int stop = baseY - (int)(height * (1.0 - reach));
            for (int y = baseY - height + 2; y <= stop; y++)
            {
                double t = (y - (baseY - height)) / (double)Math.Max(1, height);
                // Se abre hacia abajo siguiendo la ladera y serpentea.
                x += drift * 0.9 + (Noise(y / 5.0, r * 3.5, Seed + 73, 0) - 0.5) * 1.6;
                double fade = 1.0 - (y - (baseY - height + 2))
                    / (double)Math.Max(1, stop - (baseY - height + 2));
                int core = fade > 0.55 ? 3 : (fade > 0.22 ? 2 : 1);
                int px = (int)Math.Round(x);
                Put(px, y, emberRamp[core]);
                // Un pixel de rescoldo al lado, alterno, para que no sea una recta.
                if (BayerT(px, y) < 0.55)
                    Put(px + (t > 0.5 ? 1 : -1), y, emberRamp[Math.Max(0, core - 2)]);
            }
        }
    }

    // -----------------------------------------------------------------------
    // Planos de parallax
    // -----------------------------------------------------------------------

    public static void Silhouette(int[] ramp)
    {
        for (int i = 0; i < Buf.Length; i++)
        {
            if (((Buf[i] >> 24) & 255) < 128) { Buf[i] = 0; continue; }
            double luma = 0.2126 * ((Buf[i] >> 16) & 255) + 0.7152 * ((Buf[i] >> 8) & 255)
                + 0.0722 * (Buf[i] & 255);
            int index = luma < 62.0 ? 0 : (luma < 108.0 ? 1 : (luma < 164.0 ? 2 : 3));
            Buf[i] = ramp[index];
        }
    }

    // LA LIMPIEZA TIENE QUE SABER QUE EL PLANO SE REPITE.
    //
    // Estas dos pasadas miran vecinos, y en un lienzo finito la columna 0 y la W-1 no
    // lo son. Pero en pantalla SI: la capa se repite cada W px. Una pieza que cruza la
    // costura aparece partida en dos trozos, cada uno mas pequeno y mas estrecho que
    // la pieza entera, asi que el filtro borraba uno y conservaba el otro y el plano
    // dejaba de cerrar. Con los vecinos envueltos, los dos trozos son una sola isla.
    static int LeftOf(int i, int x) { return x > 0 ? i - 1 : i + (W - 1); }
    static int RightOf(int i, int x) { return x < W - 1 ? i + 1 : i - (W - 1); }

    public static void Despeckle()
    {
        int[] source = (int[])Buf.Clone();
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                if (((source[i] >> 24) & 255) < 128) continue;
                int neighbours = 0;
                if (((source[LeftOf(i, x)] >> 24) & 255) >= 128) neighbours++;
                if (((source[RightOf(i, x)] >> 24) & 255) >= 128) neighbours++;
                if (y > 0 && ((source[i - W] >> 24) & 255) >= 128) neighbours++;
                if (y < H - 1 && ((source[i + W] >> 24) & 255) >= 128) neighbours++;
                if (neighbours <= 1) Buf[i] = 0;
            }
    }

    public static void RemoveSmallIslands(int minArea, int minWidth)
    {
        var visited = new bool[Buf.Length];
        var stack = new int[Buf.Length];
        var island = new int[Buf.Length];
        for (int start = 0; start < Buf.Length; start++)
        {
            if (visited[start] || ((Buf[start] >> 24) & 255) < 128) continue;
            int top = 0, size = 0, minX = W, maxX = -1;
            bool touchesLeft = false, touchesRight = false;
            stack[top++] = start; visited[start] = true;
            while (top > 0)
            {
                int i = stack[--top];
                island[size++] = i;
                int x = i % W, y = i / W;
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (x == 0) touchesLeft = true;
                if (x == W - 1) touchesRight = true;
                int left = LeftOf(i, x), right = RightOf(i, x);
                if (!visited[left] && ((Buf[left] >> 24) & 255) >= 128)
                { visited[left] = true; stack[top++] = left; }
                if (!visited[right] && ((Buf[right] >> 24) & 255) >= 128)
                { visited[right] = true; stack[top++] = right; }
                if (y > 0 && !visited[i - W] && ((Buf[i - W] >> 24) & 255) >= 128)
                { visited[i - W] = true; stack[top++] = i - W; }
                if (y < H - 1 && !visited[i + W] && ((Buf[i + W] >> 24) & 255) >= 128)
                { visited[i + W] = true; stack[top++] = i + W; }
            }
            // Una isla que toca los dos bordes envuelve: su anchura real es el plano
            // entero, no la que mide su caja dentro del lienzo.
            int width = (touchesLeft && touchesRight) ? W : (maxX - minX + 1);
            if (size >= minArea && width >= minWidth) continue;
            for (int k = 0; k < size; k++) Buf[island[k]] = 0;
        }
    }

    public static void FillRidge(int[] ridge, int[] ramp)
    {
        double[] stops = { 0.12, 0.38, 0.70 };
        for (int x = 0; x < W; x++)
        {
            int top = ridge[x] < 0 ? 0 : ridge[x];
            for (int y = top; y < H; y++)
            {
                double t = (y - top) / (double)Math.Max(1, H - top);
                int index = 3;
                for (int s = 0; s < stops.Length; s++)
                {
                    double blend = (t - (stops[s] - 0.07)) / 0.14;
                    if (blend >= 1.0) index = 2 - s;
                    else if (blend > 0.0 && BayerT(x, y) < blend) index = 2 - s;
                }
                Buf[y * W + x] = ramp[index];
            }
        }
    }

    /// Reborde de brasa en los cantos superiores. Es el equivalente volcanico de la
    /// linea de nieve del hielo: sin el, el plano se lee como cartulina recortada.
    public static void EmberRim(int crest, int second)
    {
        int[] source = (int[])Buf.Clone();
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                if (((source[i] >> 24) & 255) < 128) continue;
                bool aboveEmpty = y == 0 || ((source[(y - 1) * W + x] >> 24) & 255) < 128;
                if (aboveEmpty) { Buf[i] = crest; continue; }
                bool twoAbove = y <= 1 || ((source[(y - 2) * W + x] >> 24) & 255) < 128;
                if (twoAbove) Buf[i] = second;
            }
    }

    /// Mide el ESCALON entre la ultima columna y la primera, no su igualdad.
    ///
    /// Ya se corrigio una vez este razonamiento para el COLOR y faltaba llevarlo al
    /// ALFA: en una capa periodica, las columnas 0 y W-1 son muestras CONSECUTIVAS de
    /// la misma funcion, asi que un perfil inclinado tiene distinta altura en cada una
    /// y eso no es una costura. Exigir alfa identico solo lo cumplen los planos con el
    /// borde plano, que es de donde venia la falsa sensacion de que la regla servia.
    ///
    /// Lo que si delata una costura es un SALTO: que la silueta empiece varios pixeles
    /// mas arriba a un lado que al otro, o que el color cambie mas que un paso de la
    /// rampa donde los dos lados tienen cuerpo.
    // Fila y colores del primer desajuste, para que el error diga DONDE falla en vez
    // de obligar a adivinar dos veces seguidas.
    public static int SeamFirstRow = -1;
    public static int SeamLeft, SeamRight;

    /// Banda de reborde: los DOS pixeles que `EmberRim` pinta bajo cada canto
    /// expuesto. Son los que siguen la pendiente del perfil, y por tanto los que
    /// cambian de fila entre dos columnas contiguas.
    static bool IsRimBand(int x, int y)
    {
        if (((Buf[y * W + x] >> 24) & 255) < 128) return false;
        for (int back = 1; back <= 2; back++)
        {
            int py = y - back;
            if (py < 0) return true;
            if (((Buf[py * W + x] >> 24) & 255) < 128) return true;
        }
        return false;
    }

    public static int SeamMismatch()
    {
        const int MaximumColorStep = 96;
        const int MaximumProfileStep = 2;

        SeamFirstRow = -1;
        int topLeft = H, topRight = H;
        for (int y = 0; y < H; y++)
            if (((Buf[y * W] >> 24) & 255) >= 128) { topLeft = y; break; }
        for (int y = 0; y < H; y++)
            if (((Buf[y * W + (W - 1)] >> 24) & 255) >= 128) { topRight = y; break; }
        int profileStep = Math.Abs(topLeft - topRight);
        if (profileStep > MaximumProfileStep) return profileStep;

        int mismatch = 0;
        for (int y = 0; y < H; y++)
        {
            // El reborde de brasa sigue la cresta, y una cresta puede aparecer a
            // media columna: bajo un saliente hay cielo y despues vuelve a haber
            // roca. En una pendiente esa cresta cae una fila mas arriba a un lado
            // que al otro, asi que comparar color justo ahi acusa de costura a la
            // inclinacion del perfil. Se salta cualquier fila que sea cresta en
            // alguno de los dos lados, no solo la primera de la columna.
            if (IsRimBand(0, y) || IsRimBand(W - 1, y)) continue;
            int left = Buf[y * W], right = Buf[y * W + (W - 1)];
            bool la = ((left >> 24) & 255) >= 128, ra = ((right >> 24) & 255) >= 128;
            // Las filas dentro del escalon del perfil tienen cuerpo en un lado y no en
            // el otro; es la pendiente, no un corte.
            if (la != ra) continue;
            if (!la) continue;
            int delta = Math.Abs(((left >> 16) & 255) - ((right >> 16) & 255))
                + Math.Abs(((left >> 8) & 255) - ((right >> 8) & 255))
                + Math.Abs((left & 255) - (right & 255));
            if (delta > MaximumColorStep)
            {
                if (SeamFirstRow < 0) { SeamFirstRow = y; SeamLeft = left; SeamRight = right; }
                mismatch++;
            }
        }
        return mismatch;
    }

    public static int OpaquePixels()
    {
        int total = 0;
        for (int i = 0; i < Buf.Length; i++) if (((Buf[i] >> 24) & 255) >= 128) total++;
        return total;
    }
}
