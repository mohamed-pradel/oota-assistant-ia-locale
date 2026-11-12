// Correcteur d'orthographe intégré à Windows (ISpellChecker, Windows 8 et plus), utilisé par assistant.ps1
// pour savoir si une demande contient des fautes AVANT d'appeler l'IA « Corriger » (gain ~1 à 3 s par question).
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace OotaOrtho {
    [ComImport, Guid("B7C82D61-FBE8-4B47-9B27-6C0D2E0DE0A3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface ISpellingError {
        uint StartIndex { get; }
        uint Length { get; }
        int CorrectiveAction { get; }
        string Replacement { [return: MarshalAs(UnmanagedType.LPWStr)] get; }
    }

    [ComImport, Guid("803E3BD4-2828-4410-8290-418D1D73C762"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IEnumSpellingError {
        [PreserveSig] int Next(out ISpellingError value);
    }

    [ComImport, Guid("B6FD0B71-E2BC-4653-8D05-F197E412770B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface ISpellChecker {
        string LanguageTag { [return: MarshalAs(UnmanagedType.LPWStr)] get; }
        IEnumSpellingError Check([MarshalAs(UnmanagedType.LPWStr)] string text);
    }

    [ComImport, Guid("8E018A9D-2415-4677-BF08-794EA61F94BB"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface ISpellCheckerFactory {
        object SupportedLanguages { [return: MarshalAs(UnmanagedType.IUnknown)] get; }
        [return: MarshalAs(UnmanagedType.Bool)] bool IsSupported([MarshalAs(UnmanagedType.LPWStr)] string languageTag);
        ISpellChecker CreateSpellChecker([MarshalAs(UnmanagedType.LPWStr)] string languageTag);
    }

    [ComImport, Guid("7AB36653-1796-484B-BDFA-E74F1DB7C1DC")]
    public class SpellCheckerFactoryClass { }

    public static class Verif {
        static ISpellChecker correcteur;

        public static bool Disponible(string langue) {
            try {
                var f = (ISpellCheckerFactory)new SpellCheckerFactoryClass();
                if (!f.IsSupported(langue)) return false;
                correcteur = f.CreateSpellChecker(langue);
                return true;
            } catch { return false; }
        }

        // Renvoie les mots que le dictionnaire Windows ne connaît pas
        public static string[] MotsInconnus(string texte) {
            var l = new List<string>();
            if (correcteur == null || string.IsNullOrEmpty(texte)) return l.ToArray();
            IEnumSpellingError e = correcteur.Check(texte);
            ISpellingError err;
            while (e.Next(out err) == 0 && err != null) {
                l.Add(texte.Substring((int)err.StartIndex, (int)err.Length));
            }
            return l.ToArray();
        }
    }
}
