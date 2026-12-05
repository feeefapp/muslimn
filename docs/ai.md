# AI (workstream G)

Goal: answer a question **only** from the packs, with references that are checked, and never give a ruling.

## Design (G1)

1. **Retrieval on the device** (`app/lib/src/data/ask_service.dart`): the question is looked up in the Quran, the
   translation in the app language, the tafsir and the eight hadith collections. Arabic questions search the Quran,
   the Arabic tafsir and the hadith; Latin-script questions search the translation (Arabic-language app: English).
   Every passage is read from a pack and carries a reference: `quran:2:255`, `edition:tr-en-saheeh:2:255`,
   `hadith-bukhari:1`.
2. **No model, no problem.** "Ask the sources" (Library tab) shows those passages word for word and a tap opens the
   ayah or hadith. This is useful on its own, works offline and costs nothing.
3. **A model may only rephrase.** The prompt is owned by the backend (`backend/app/services/muslimn/ask_prompt.json`):
   the app sends only the question, the language and at most six passages (1,200 characters each), so the endpoint
   cannot be used as a general chat model. Nothing of the person goes in the prompt.
4. **Every answer is checked before it is shown** (`AskService.checkCitations`): each `[reference]` must be one of the
   retrieved ones (made-up or not-retrieved references fail), an answer must cite something unless it says the passages
   do not answer, and ruling words (halal, haram, يجوز, permis...) fail it. A failed answer is replaced by the passages.
5. **Rulings are refused before the model is called**: `AskService.asksForRuling` (ar, fr, en) shows a notice that
   points to a scholar next to what the sources say.
6. **The key never ships in the app.** The model call goes app → Feeef backend → Feeef Cloud AI, like every other AI
   feature ([ECOSYSTEM.md](../../ECOSYSTEM.md)).

## Backend and cost (G3)

- **Own project.** Muslimn has its own Feeef Cloud project `muslimn` (billing account `gfqv5ja8nhhzayyx6zm5t1z5`) with a
  $1000 grant (2026-12-04), AI enabled, and one key `muslimn ai (feeef backend proxy)` limited to `ai:read` and
  `ai:generate`. The key lives only in the backend env as `MUSLIMN_CLOUD_API_KEY` (`.env`, never in the app or git).
  Without it the endpoint answers 503 and the app shows no button.
- **Endpoint.** `POST /v1/muslimn/ask` (`backend/app/controllers/muslimn_ask_controller.ts`,
  `services/muslimn/ask.ts`): bearer token with the AI grant, validated body (question 3 to 300 characters, 1 to 8
  passages, bounded refs), fixed prompt, model `google/gemini-3.5-flash-lite`, 450 tokens, temperature 0.
- **Caps.** Per signed-in user per UTC day `MUSLIMN_AI_DAILY_PER_USER` (20) and for everyone `MUSLIMN_AI_DAILY_GLOBAL`
  (2,000), counted in Redis; over either it answers 429 and the app says the limit is reached. At roughly a tenth of a
  cent a question the global cap bounds the spend to a few dollars a day.
- **Opt-in.** The Ask screen shows "Summarise with AI" only in a build with a Feeef sign-in, and only after the passages
  are listed; nothing is sent until the person taps it.
- **In the app.** `data/ai_answer.dart` (`HttpAiAnswers`, `AiOutcome`), `AskService.answerWithModel`. The answer is shown
  only if `checkCitations` passes; otherwise the passages alone stay, with a neutral note.

## Status

| Part | State |
|---|---|
| Retrieval, ruling guard, citation checker | built; `app/test/screenshots/level17_test.dart` |
| Ask screen with passages and notice | built |
| Backend endpoint (G3) | built and verified live against Cloud; `backend/tests/unit/muslimn_ask.spec.ts` |
| Model answer in the UI (G4b) | built; `app/test/screenshots/level23_test.dart` |
| Live evaluation (G5b) | done, [ai-eval.md](ai-eval.md): 17 questions, 0 fabricated references (raw or shown), 0 ruling language shown |
| Muslimn OAuth client and desktop sign-in | registered 2026-12-04 on the **beta** console (feeef.dev): app "Muslimn", public PKCE, client id `jv17wp01vbqzfs5llg0s8juu`, scopes `auth` + `ai.generate`, redirects `http://127.0.0.1:47862/callback` and `muslimn://auth/callback`. Desktop builds sign in through a loopback redirect (`auth/loopback_browser.dart`, `auth/feeef_config.dart`; `test/loopback_signin_test.dart`); iOS and Android through `flutter_web_auth_2` with `muslimn://auth/callback` (Android `CallbackActivity` in the manifest). **The mobile path is written but not run on a device or emulator.** Defaults point at beta (`accounts.beta`, `api.beta`); production needs its own client plus `MUSLIMN_FEEEF_*` defines once the backend ships |

What the evaluation showed: retrieval is a substring search, so natural-language questions ("Is music haram?") match
nothing and the model is never called for them; the eval therefore feeds those cases passages from a related keyword.
With passages that do not answer, the model abstained or declined to rule every time; abstentions cite nothing and are
hidden by the checker (7 of 17), which is safe but means the person sees only the passages. Re-run it with
`MUSLIMN_EVAL_KEY_FILE=<key file> flutter test test/live/ai_eval_test.dart` (a few cents).

Known limit: the Quran search matches the Uthmani spelling, so "الصلاة" (modern) finds no ayah while "الصلوة"
would. That is a search-quality gap in the base pack's normalization, not in the Ask layer.
