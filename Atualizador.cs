// Compilar como aplicação Windows com compilar-atualizador.ps1.
using System;
using System.IO;
using System.IO.Compression;
using System.Diagnostics;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;

static class Atualizador {
    static readonly string Stage = AppDomain.CurrentDomain.BaseDirectory;
    static readonly string Destination = Path.Combine(Directory.GetParent(Stage.TrimEnd(Path.DirectorySeparatorChar)).FullName, "Fut4Fun.exe");
    static readonly string Token = new DirectoryInfo(Stage).Name;
    static string Local(string file) { return Path.Combine(Stage,file); }

    static void Prepare(string digest) {
        using (var input = File.OpenRead(Local("pacote.zip")))
        using (var hash = SHA256.Create()) {
            if (BitConverter.ToString(hash.ComputeHash(input)).Replace("-", "").ToLowerInvariant() != digest)
                throw new InvalidDataException("O arquivo não confere com o SHA-256 da release.");
            input.Position = 0;
            using (var zip = new ZipArchive(input,ZipArchiveMode.Read)) {
                var exe = zip.GetEntry("Fut4Fun.exe");
                if (exe == null || exe.Length < 1048576 || exe.Length > 536870912)
                    throw new InvalidDataException("O ZIP não contém um Fut4Fun.exe válido na raiz.");
                // Apenas o executável, sem extrair caminhos enviados pelo ZIP.
                using (var src = exe.Open())
                using (var dest = new FileStream(Local("novo.exe"),FileMode.CreateNew,FileAccess.ReadWrite)) {
                    byte[] block = new byte[65536];
                    int n;
                    while ((n = src.Read(block,0,block.Length)) > 0) {
                        if (dest.Length+n > exe.Length) throw new InvalidDataException();
                        dest.Write(block,0,n);
                    }
                    dest.Flush(true);
                    dest.Position = 0;
                    if (dest.Length != exe.Length || dest.ReadByte()!=77 || dest.ReadByte()!=90)
                        throw new InvalidDataException("Formato de executável inválido.");
                }
            }
        }
    }

    static Process StartGame(string mode) {
        return Process.Start(new ProcessStartInfo {
            FileName = Destination, WorkingDirectory = Path.GetDirectoryName(Destination),
            UseShellExecute = false, Arguments = "-- "+mode+" "+Token
        });
    }

    static bool Confirmed(Process game, string version) {
        for (int i=0; i<450; i++) {
            if (File.Exists(Local("iniciado"))) {
                try {
                    if (File.ReadAllText(Local("iniciado")).Trim()==version) return true;
                } catch (IOException) {}
            }
            if (game.WaitForExit(100)) return false;
        }
        // Não interromper à força uma janela que ainda esteja iniciando.
        game.WaitForExit();
        return File.Exists(Local("iniciado")) && File.ReadAllText(Local("iniciado")).Trim()==version;
    }

    static int Main(string[] args) {
        if (args.Length!=3 || !Regex.IsMatch(Token,@"^fut-update-[0-9a-f]{24}$") ||
            !Regex.IsMatch(args[1],"^[0-9a-f]{64}$") || !File.Exists(Destination)) return 1;
        bool swapped = false;
        bool closed = false;
        try {
            using (var parent = Process.GetProcessById(int.Parse(args[0]))) {
                if (!String.Equals(parent.MainModule.FileName,Destination,StringComparison.OrdinalIgnoreCase)) return 2;
                Prepare(args[1]);
                File.WriteAllText(Local("esperado"),args[2]);
                File.WriteAllText(Local("pronto"),"ok");
                if (!parent.WaitForExit(30000) || !File.Exists(Local("instalar"))) return 3;
            }
            closed = true;
            for (int i=0; ; i++) {
                try {
                    File.Replace(Local("novo.exe"),Destination,Local("anterior.exe"));
                    swapped = true;
                    break;
                } catch (IOException) {
                    if (i>=40) throw;
                    Thread.Sleep(100);
                }
            }
            using (var game = StartGame("--atualizado")) {
                if (!Confirmed(game,args[2])) throw new IOException("A nova versão não iniciou.");
            }
            try { File.WriteAllText(Local("concluido"),"ok"); } catch (IOException) {}
            return 0;
        } catch (Exception error) {
            try {
                File.WriteAllText(Local("erro"),error.Message);
                if (closed) {
                    if (swapped) File.Replace(Local("anterior.exe"),Destination,null);
                    StartGame("--restaurado");
                }
            } catch (Exception) {
                System.Windows.Forms.MessageBox.Show("Abra o backup anterior.exe na pasta "+Stage+" para recuperar o jogo.","Fut4Fun");
            }
            return 4;
        }
    }
}