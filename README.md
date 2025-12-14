# Git worktree — Guide complet (workflow personnel)

## TL;DR;

- **Un worktree = un contexte de travail jetable**
- **Une branche = un historique précieux (jamais supprimé automatiquement)**
- 3 commandes au quotidien :
  ```powershell
  wt feature <slug> -Ticket YCT-1234
  wt-ls
  wt-rm feature/<slug>
  ```
- Pas de `git checkout` pour changer de contexte
- Rider pour commit / push, CLI pour branches & worktrees

---

## 1. Objectif du document

Ce document décrit le **workflow Git worktree** utilisé dans ce repository ainsi que les **scripts PowerShell associés**.

Objectifs :
- travailler sur plusieurs branches en parallèle sans stasher
- garder une organisation physique claire et prévisible
- éviter les pièges classiques (detached HEAD, suppression accidentelle)
- rester **safe by design**

---

## 2. Principes fondamentaux

### 2.1 Un dépôt, plusieurs worktrees
- Un seul dépôt Git
- Plusieurs dossiers de travail (worktrees)
- Chaque worktree est attaché à une branche ou un commit

### 2.2 Séparation volontaire des responsabilités
- **Worktree** : contexte de travail (jetable)
- **Branche** : historique Git (décision explicite)

👉 Supprimer un worktree **ne supprime jamais une branche**.

---

## 3. Organisation des dossiers

Convention utilisée :

```
C:\src\Github\
  git-training                         (worktree principal, main)
  git-training--feature-xxx
  git-training--hotfix-xxx
  git-training--review-xxx
```

Règles :
- tous les worktrees sont au même niveau
- le nom du dossier reflète la branche
- aucun worktree imbriqué dans un autre

---

## 4. Scripts PowerShell disponibles

Les scripts sont définis dans le profil PowerShell (`$PROFILE`).

### 4.1 `wt` — Créer une nouvelle branche + worktree

#### Intention
Commande standard pour démarrer une nouvelle tâche.
Elle crée :
- une branche Git
- un worktree dédié
- un dossier physique cohérent

Sans `git checkout`, sans stash, sans ambiguïté.

#### Syntaxe
```powershell
wt <type> <slug> [-Ticket <TICKET-ID>]
```

#### Paramètres

##### `<type>` (obligatoire)
Préfixe de branche et type de travail.

Valeurs autorisées (exemple) :
- feature
- hotfix
- bugfix
- spike
- chore
- review
- release

##### `<slug>` (obligatoire)
Description courte en **kebab-case**.

Règles :
- minuscules uniquement
- chiffres autorisés
- séparateur `-`
- pas d’espace, pas d’underscore

Exemples :
```
kyc-income-proof
fix-nullref-auth
update-ci-pipeline
```

##### `-Ticket <TICKET-ID>` (optionnel)
Identifiant de ticket (Jira, Azure DevOps…).

Format :
```
ABC-1234
```

#### Exemple complet
```powershell
wt feature kyc-income-proof -Ticket YCT-1234
```

Résultat :
- branche : `feature/yct-1234-kyc-income-proof`
- dossier : `git-training--feature-yct-1234-kyc-income-proof`

#### Garanties
`wt` :
- refuse si la branche existe déjà
- refuse si le dossier existe déjà
- ne supprime jamais de branche
- ne touche pas au remote

---

### 4.2 `wt-attach` — Attacher une branche existante

#### Branche locale
```powershell
wt-attach feature/kyc-income-proof
```

#### Branche distante (review / PR)
```powershell
git fetch origin
wt-attach origin/feature/kyc-income-proof
```

Comportement :
- crée automatiquement une branche locale
- configure le tracking `origin/...`
- évite tout *detached HEAD*

---

### 4.3 `wt-ls` — Lister les worktrees

```powershell
wt-ls
```

Affiche :
- le worktree principal (`[main]`)
- les worktrees secondaires
- la branche associée ou `(detached)`

Commande à utiliser avant toute suppression.

---

### 4.4 `wt-rm` — Supprimer un worktree (par branche)

```powershell
wt-rm feature/yct-1234-kyc-income-proof
```

Effet :
- supprime le dossier du worktree
- détache la branche
- **ne supprime pas la branche**

Choix volontairement safe.

---

## 5. Commandes Git natives utiles

Supprimer un worktree par chemin :
```powershell
git worktree remove <path>
```

Forcer si nécessaire :
```powershell
git worktree remove --force <path>
```

Nettoyer les références orphelines :
```powershell
git worktree prune
```

---

## 6. Suppression des branches (volontairement manuelle)

La suppression d’une branche est une décision explicite.

Branche locale :
```powershell
git branch -d feature/xxx
```

Branche distante :
```powershell
git push origin --delete feature/xxx
```

Toujours vérifier avant :
```powershell
git branch --merged
```

---

## 7. Workflow quotidien recommandé

1. Démarrer une tâche
```powershell
wt feature <slug> -Ticket YCT-1234
```

2. Travailler (Rider pour commit / push)

3. Vérifier l’état
```powershell
wt-ls
```

4. Nettoyer le contexte
```powershell
wt-rm feature/<slug>
```

---

## 8. Règles à retenir

- ne pas utiliser `git checkout` pour gérer les contextes
- un worktree = un objectif clair
- les worktrees sont temporaires
- les branches sont conservées par défaut

---

## 9. Résumé final

> **Les worktrees sont jetables.  
> Les branches sont précieuses.**
