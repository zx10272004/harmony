# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

HarmonyOS NEXT 记账应用 (bill-tracking app). Built with ArkTS for HarmonyOS API 24 (6.1.1), Stage mode, using relational database (`@ohos.data.relationalStore`) for persistence.

## Build & Run

- **Build**: Open in DevEco Studio, or use `hvigorw assembleHap` from CLI
- **Target**: `entry/build/default/outputs/default/entry-default-unsigned.hap`
- **Linter config**: `code-linter.json5` (ArkTS + security rules from `@performance` and `@typescript-eslint`)

## Architecture

```
entry/src/main/ets/
├── entity/Account.ets          # Data model: id, name, revenue(0=支出/1=收入), date, price
├── database/AccountRdbUtil.ets # Static CRUD helper over relationalStore.RdbStore
├── entryability/EntryAbility.ets  # App entry: inits DB on WindowStageCreate
├── entrybackupability/EntryBackupAbility.ets  # Closes DB on backup
└── pages/Index.ets             # Single-page UI: list, add/edit/delete sheets, month filter
```

**Data flow**: `Index.ets` ← `AccountRdbUtil` (static methods) → `relationalStore.RdbStore` → SQLite (`RdbAccount.db`)

**DB schema** — table `ACCOUNT`: `ID INTEGER PK AUTOINCREMENT`, `NAME STRING`, `REVENUE INTEGER`, `DATE STRING`, `PRICE NUMERIC`. Date format: `"2025年7月1日 12:30:45"`.

**Key patterns**:
- `AccountRdbUtil` uses a static `rdbStore` singleton, initialized once from `UIAbilityContext` via `initDB()`. All CRUD methods check `!rdbStore` and throw `"数据库未初始化"`.
- `Index.ets` merges add/update into a single `.bindSheet()` controlled by `isShowSheet` + `sheetMode: 'add' | 'update'`. The builder content references an `@Builder` method — ArkTS does NOT allow inline arrow functions in `.bindSheet()`.
- After every CRUD operation, the page explicitly calls `getAccountList()` to refresh. A `dataChange` listener on `SUBSCRIBE_TYPE_LOCAL_DETAILS` serves as a secondary refresh path.
- Month filtering uses `RdbPredicates.contains("DATE", "${year}年${month}")` — the year prefix prevents `"1月"` from falsely matching records from `"11月"`.

## ArkTS Rules to Remember

- `.bindSheet()` second argument must be a `@Builder` method reference, not an inline arrow function. Move `.bindSheet()` before `.expandSafeArea()` in modifier chains.
- Only one `.bindSheet()` per component. Use conditional rendering inside a single `@Builder` when there are multiple sheet modes.
- `@Builder` methods can contain `if/else` for conditional UI.
- Avoid `as` type casts on HarmonyOS system types (e.g., `BackupExtensionContext` is not compatible with `UIAbilityContext`).

## Key Dependencies

- `@ohos.data.relationalStore` — SQLite via RDB store
- `@ohos.promptAction` — Toast and dialog
- `@kit.AbilityKit`, `@kit.ArkUI`, `@kit.PerformanceAnalysisKit` (hilog)
- Test: `@ohos/hypium`, `@ohos/hamock`
