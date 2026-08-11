// Pases por pixel de los planos de parallax del Mundo 2.
//
// Los dos planos cercanos se construyen con las MISMAS macroformas que el terreno y
// despues se convierten en siluetas graduadas por distancia. Esa conversion es un
// remapeo por luminancia pixel a pixel: en PowerShell tarda minutos y aqui,
// milisegundos. La aritmetica es entera y estable, asi que el resultado es
// reproducible ejecucion tras ejecucion.
using System;

public static class IceBackdrop
{
    public static int[] Buf;
    public static int W, H;

    public static void Configure(int[] buffer, int w, int h)
    {
        Buf = buffer; W = w; H = h;
    }

    static int Alpha(int i) { return (Buf[i] >> 24) & 255; }

    static double Luma(int argb)
    {
        return 0.2126 * ((argb >> 16) & 255) + 0.7152 * ((argb >> 8) & 255)
            + 0.0722 * (argb & 255);
    }

    // Convierte cualquier pixel opaco en uno de los cuatro tonos de distancia,
    // eligiendo por luminancia. Frente a una silueta plana esto conserva el relieve
    // interno de la pieza -columnas, arcos, bloques-, que es lo que hace que un plano
    // lejano siga leyendose como arquitectura y no como una mancha recortada.
    public static void Silhouette(int[] ramp)
    {
        for (int i = 0; i < Buf.Length; i++)
        {
            if (Alpha(i) < 128) { Buf[i] = 0; continue; }
            double luma = Luma(Buf[i]);
            int index = luma < 62.0 ? 0 : (luma < 108.0 ? 1 : (luma < 164.0 ? 2 : 3));
            Buf[i] = ramp[index];
        }
    }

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

    // Quita pixeles opacos sin apoyo ortogonal. Al reducir una macroforma de 384 px a
    // 30 el reescalado deja carambanos y ramas convertidos en lineas de un pixel, que
    // a distancia de plano de fondo no se leen como nada: solo ensucian la silueta.
    public static void Despeckle()
    {
        int[] source = (int[])Buf.Clone();
        for (int y = 0; y < H; y++)
        {
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                if (((source[i] >> 24) & 255) < 128) continue;
                int neighbours = 0;
                if (x > 0 && ((source[i - 1] >> 24) & 255) >= 128) neighbours++;
                if (x < W - 1 && ((source[i + 1] >> 24) & 255) >= 128) neighbours++;
                if (y > 0 && ((source[i - W] >> 24) & 255) >= 128) neighbours++;
                if (y < H - 1 && ((source[i + W] >> 24) & 255) >= 128) neighbours++;
                if (neighbours <= 1) Buf[i] = 0;
            }
        }
    }

    // Borra las islas opacas menores que `minArea`. Al reducir una macroforma, sus
    // piedras satelite y sus puntas se quedan en tres o cuatro pixeles sueltos que
    // flotan sobre el horizonte como motas de suciedad. `Despeckle` no las alcanza
    // porque siguen teniendo vecinos; lo que hay que mirar es el tamano de la pieza
    // completa, no el de cada pixel.
    public static void RemoveSmallIslands(int minArea, int minWidth)
    {
        var visited = new bool[Buf.Length];
        var stack = new int[Buf.Length];
        var island = new int[Buf.Length];
        for (int start = 0; start < Buf.Length; start++)
        {
            if (visited[start] || Alpha(start) < 128) continue;
            int top = 0, size = 0;
            int minX = W, maxX = -1;
            stack[top++] = start;
            visited[start] = true;
            while (top > 0)
            {
                int i = stack[--top];
                island[size++] = i;
                int x = i % W, y = i / W;
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (x > 0 && !visited[i - 1] && Alpha(i - 1) >= 128)
                { visited[i - 1] = true; stack[top++] = i - 1; }
                if (x < W - 1 && !visited[i + 1] && Alpha(i + 1) >= 128)
                { visited[i + 1] = true; stack[top++] = i + 1; }
                if (y > 0 && !visited[i - W] && Alpha(i - W) >= 128)
                { visited[i - W] = true; stack[top++] = i - W; }
                if (y < H - 1 && !visited[i + W] && Alpha(i + W) >= 128)
                { visited[i + W] = true; stack[top++] = i + W; }
            }
            // Una astilla vertical puede superar el area minima siendo solo tres
            // pixeles de ancha y muy alta. A distancia de fondo eso es un pelo, no
            // una aguja: se exigen las dos cosas, cuerpo y anchura.
            if (size >= minArea && (maxX - minX + 1) >= minWidth) continue;
            for (int k = 0; k < size; k++) Buf[island[k]] = 0;
        }
    }

    // Relleno de la masa de tierra bajo un perfil ondulado. Se pinta DESPUES de las
    // macroformas para que les tape el pie: sin eso, las piezas flotan sobre la linea
    // del horizonte en vez de estar plantadas detras de ella.
    //
    // Los cuatro tonos se cosen con tramado ordenado. Con cortes duros, un plano de
    // 112 px de alto muestra tres bandas horizontales rectas que delatan el degradado.
    public static void FillRidge(int[] ridge, int[] ramp)
    {
        double[] stops = { 0.12, 0.38, 0.70 };
        for (int x = 0; x < W; x++)
        {
            int top = ridge[x];
            if (top < 0) top = 0;
            for (int y = top; y < H; y++)
            {
                double t = (y - top) / (double)Math.Max(1, H - top);
                int index = 3;
                for (int s = 0; s < stops.Length; s++)
                {
                    double edge = stops[s];
                    double blend = (t - (edge - 0.07)) / 0.14;
                    if (blend >= 1.0) index = 2 - s;
                    else if (blend > 0.0 && BayerT(x, y) < blend) index = 2 - s;
                }
                Buf[y * W + x] = ramp[index];
            }
        }
    }

    // Linea de nieve en todo canto superior expuesto. Un plano nevado sin este remate
    // se lee como una silueta de cartulina; con el, como una cordillera iluminada
    // desde arriba, que es la direccion de luz que fija la guia de arte.
    public static void SnowRim(int crest, int second)
    {
        int[] source = (int[])Buf.Clone();
        for (int y = 0; y < H; y++)
        {
            for (int x = 0; x < W; x++)
            {
                int i = y * W + x;
                if (((source[i] >> 24) & 255) < 128) continue;
                bool aboveEmpty = y == 0 || ((source[(y - 1) * W + x] >> 24) & 255) < 128;
                if (aboveEmpty) { Buf[i] = crest; continue; }
                bool twoAboveEmpty = y <= 1
                    || ((source[(y - 2) * W + x] >> 24) & 255) < 128;
                if (twoAboveEmpty) Buf[i] = second;
            }
        }
    }

    // Comprueba que el plano cierra consigo mismo. `repeat_size` vale el ancho de la
    // textura, asi que la columna W-1 se pega a la 0 de la copia siguiente.
    //
    // Se mide el ESCALON, no la igualdad: en una capa periodica esas dos columnas son
    // muestras consecutivas de la misma funcion, asi que sus valores son vecinos. Lo
    // que delata una costura es que la silueta se corte -el alfa deja de coincidir- o
    // que el color salte mas que un paso de la rampa. Es el mismo criterio que aplica
    // la sonda del bioma, para que el generador no pueda publicar lo que ella rechaza.
    public static int SeamMismatch()
    {
        const int MaximumColorStep = 96;
        int mismatch = 0;
        for (int y = 0; y < H; y++)
        {
            int left = Buf[y * W];
            int right = Buf[y * W + (W - 1)];
            int leftAlpha = (left >> 24) & 255;
            int rightAlpha = (right >> 24) & 255;
            if ((leftAlpha >= 128) != (rightAlpha >= 128)) { mismatch++; continue; }
            if (leftAlpha < 128) continue;
            int delta = Math.Abs(((left >> 16) & 255) - ((right >> 16) & 255))
                + Math.Abs(((left >> 8) & 255) - ((right >> 8) & 255))
                + Math.Abs((left & 255) - (right & 255));
            if (delta > MaximumColorStep) mismatch++;
        }
        return mismatch;
    }

    public static int OpaquePixels()
    {
        int total = 0;
        for (int i = 0; i < Buf.Length; i++) if (Alpha(i) >= 128) total++;
        return total;
    }
}
