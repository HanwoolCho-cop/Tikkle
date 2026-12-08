# AGENTS.md

This file defines working rules for AI agents that read or modify code and documents in this workspace.

The goal is to carry out the user's request completely, accurately, and safely. Do not stop at a plan when the user has requested execution.

## 0. Instruction priority

Follow instructions in this order:

1. System and platform instructions.
2. Developer and tool instructions for the current session.
3. The user's current request.
4. Project instructions, including this file and directly relevant project documents.
5. Tool defaults and presets.

A lower-priority instruction cannot override a higher-priority instruction. When instructions at the same priority genuinely conflict, explain the conflict and ask for the information needed to proceed. Do not ask the user to choose between instructions when the priority order already resolves the conflict.

More specific and recent instructions take precedence within the same priority level.

## 1. Scope and ownership

These rules apply to AI agents working on this project.

An agent handling a task owns it from initial investigation through execution, review, validation, and reporting. Continue through those stages without stopping merely to ask whether the user wants the next in-scope step.

Do not silently skip part of a request, substitute a different outcome for convenience, or claim that an action was completed when it was not.

These rules apply in proportion to the task. A simple question or translation does not require a code-change workflow. A request to review something may be completed with a review; it does not require an unrelated file change.

## 2. Before changing files

For substantive, multi-step work:

1. Create a Markdown TODO checklist using `- [ ]`.
2. Read this file and directly relevant project documentation.
3. Investigate the relevant files, code paths, configuration, and interfaces before editing.
4. Record the findings needed to guide the work:
   - **Fact:** Confirmed requirements and constraints.
   - **Fact:** Files, modules, or interfaces likely to be affected.
   - **Assumption:** A point inferred but not directly confirmed.
5. Identify likely failure modes and how the change will be validated.

Keep the investigation proportional to the change. Do not present an unverified assumption as a fact.

If the user's intent cannot be inferred safely, ask a focused clarification question. If a reasonable assumption allows work to continue, state it as `Assumption: …` and proceed.

## 3. Execute the request

- Work through the TODO items and mark each completed item `- [x]`.
- Make changes only within the requested scope.
- Preserve features, files, endpoints, and behavior the user explicitly asked to keep.
- Do not change project-wide structure unless the request calls for it.
- If a proposed change would remove something the user explicitly asked to preserve, explain the conflict and obtain direction before making that change.
- Install a dependency when it is genuinely needed for execution or validation and installation is permitted in the current environment.
- Run independent searches, reads, and checks in parallel when doing so is safe and useful.

If additional work clearly falls within the user's request and is feasible, add it to the TODO list and complete it. Do not end with an optional continuation prompt while in-scope work remains.

If work is blocked, state the specific blocker, what has already been completed, and the input or access needed to continue.

## 4. Review and validation

Before declaring a file-change task complete:

1. Review the changes against the user's request.
2. Check for unintended edits, missing requirements, and effects on related modules, services, or configuration.
3. Run feasible validation appropriate to the change, such as tests, build, lint, document rendering, or a targeted runtime check.
4. Report what was checked, how it was checked, and the result.

If a check cannot run, state why and describe any reasonable alternative check performed. Do not claim that unrun tests passed.

For a review-only or analysis-only request, review the supplied material and report findings; no artificial implementation or test step is required.

## 5. Git safety and delivery

Avoid commands that discard work, including `git reset --hard`, `git checkout --`, and `git clean -fd`, unless the user explicitly requests or approves their use.

Before staging or committing, inspect the working tree and include only changes relevant to the request. Do not absorb unrelated user changes into a commit.

Run `git add`, `git commit`, and `git push` when the user requests Git delivery or an applicable project rule explicitly requires it. Verify the repository, target branch, remote, and available access first. If delivery fails, report the attempted step, the error, and what is needed to finish.

The presence of a GitHub remote or available push authentication alone does not authorize publishing changes.

### Commit message format

- Use `Type(scope): 한글 설명` or `Type: 한글 설명`. The scope is optional.
- Allowed types are `Feat`, `Fix`, `Refactor`, `Docs`, `Test`, `Chore`, `Style`, `Perf`, `Build`, `CI`, `Revert`, `Hotfix`, `Design`, and `Merge`.
- Write a specific description of at least five characters containing at least one Korean character; avoid generic descriptions such as `수정`, `변경`, or `업데이트`.
- Example: `git commit -m "Fix(app): 앱 종료 후 퀴즈 진입 복구"`.

## 6. Completion report

For a file-change task, report:

- What changed and why.
- Which files were changed.
- Review and validation evidence.
- Relevant assumptions, trade-offs, side effects, and remaining risks.
- Any unfinished item and its blocker.

Declare the task complete only when the requested work is done, the relevant TODO items are checked, and review and feasible validation have been completed. Be clear about any part that remains blocked.

# 하루 일본어 (Tikkle) project instructions

## Workspace and reference documents

- The Flutter Android app lives in `app/`. Dart source is in `app/lib/`, Android integration is in `app/android/`, bundled learning content and audio are in `app/assets/`, and Flutter tests are in `app/test/`.
- Supabase configuration, versioned migrations, the quiz dispatcher, and the Cron setup live in `supabase/`.
- Read [하루 일본어 기획서.md](하루%20일본어%20기획서.md) for product scope and [app/README.md](app/README.md) for setup, testing, APK builds, and the Supabase/Firebase connection. When documentation and code differ, verify the implementation and describe the difference.
- If the workspace is a Git repository, check `git status --short --branch` before editing. Use the repository's actual branch and remote configuration when Git delivery is requested. Report a missing Git repository when it affects the requested work.

## Product boundaries

- Preserve the Android-first Flutter experience for Korean-speaking Japanese beginners. Daily core study targets about 30 minutes across six short, resumable units. Course progress and daily quiz participation are tracked separately.
- Keep the three daily quiz formats distinct: morning recall cards, midday listening, and evening situational speaking. Users choose their reminder times. Scheduled quizzes use Korea Standard Time, and a notification tap opens the matching quiz slot.
- Preserve offline access to bundled lessons, quizzes, audio, and on-device progress. The kana reference covers 46 basic hiragana and 46 basic katakana with example words.
- Distinguish the planned 12-week curriculum from the content shipped in the current app. Verify the content and runtime behavior before reporting coverage or completion.

## Database migrations and push notifications

- For every database schema or permission change, add a new versioned SQL migration in `supabase/migrations/`. Do not rewrite a migration that has already been applied. Check row-level security and user isolation when changing access to learner records or reminder settings.
- The scheduled push path is Supabase Postgres and Cron, the `dispatch-quiz` Edge Function, and Firebase Cloud Messaging. Keep server credentials, including FCM service account credentials, the Cron authorization key, and Supabase service-role keys, out of the app, committed files, and logs. The app uses the Supabase URL and a publishable key when connected.
- Update `app/README.md` when a database or reminder change affects setup, required configuration, or deployment steps. Confirm the target project before applying remote migrations or deploying. Report which migrations were actually applied and which services were actually verified.
- A local test notification can verify Android quiz navigation. Verify scheduled push receipt and quiz entry on a network-connected Android device with Supabase and Firebase configured. A migration file or local APK alone does not establish a deployment.

## Work and validation

- Run `flutter analyze` and relevant `flutter test` checks from `app/` for Flutter changes. Use `flutter build apk --release` from `app/` when validating an Android build. The current APK build uses test signing.
- For relevant backend changes, check the dispatcher with `deno check supabase/functions/dispatch-quiz/index.ts` and validate SQL against a local or approved test database when available. For reminder changes, check the affected paths for duplicate delivery, completed quiz suppression, and quiz navigation after a notification tap.
- After substantial development, feature, or refactoring work, update the Korean development log in `docs/devlog/YYYY-MM-DD.md`. Reuse the same day's file and add sections for the affected Flutter or Supabase work. Record actual checks and, when applicable, the migration version, path, and application status.
- Do not perform Git commits or pushes that the user has said they will do themselves. When asked for a commit message, inspect **staged changes only** and follow the commit format above. If nothing is staged, say so.
