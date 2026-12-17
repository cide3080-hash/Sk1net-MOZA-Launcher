# Fermer AIDA64 — EXE autonome

- Un seul fichier : `Fermer_AIDA64.exe`.
- Aucun terminal ni fenêtre PowerShell.
- Demande une fermeture normale à toutes les fenêtres AIDA64, y compris les fenêtres masquées.
- Attend deux secondes après l'envoi de `WM_CLOSE`.
- Ne tue jamais le processus : si AIDA64 refuse de fermer ou reste actif, l'utilitaire le laisse fonctionner.
- Publication autonome Windows x64 avec .NET inclus.

Le binaire est publié par GitHub Actions dans l'artefact `Fermer-AIDA64-EXE`.
