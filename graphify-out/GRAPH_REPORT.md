# Graph Report - PKS-RESORT-PROJECT-main  (2026-11-30)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 121 nodes · 260 edges · 11 communities (8 shown, 3 thin omitted)
- Extraction: 96% EXTRACTED · 4% INFERRED · 0% AMBIGUOUS · INFERRED: 10 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- app.js
- schema_and_seed.sql
- package.json
- bindEvents
- server.js
- validationError
- db.js
- calculateTotal
- ApiError
- requireInteger

## God Nodes (most connected - your core abstractions)
1. `schedules` - 14 edges
2. `bindEvents()` - 13 edges
3. `validationError()` - 13 edges
4. `updateFormHints()` - 10 edges
5. `apiRequest()` - 10 edges
6. `showToast()` - 9 edges
7. `selectedTier()` - 8 edges
8. `updateBalanceHint()` - 8 edges
9. `updateDateHint()` - 8 edges
10. `init()` - 8 edges

## Surprising Connections (you probably didn't know these)
- `bindEvents()` --indirect_call--> `handleDateChange()`  [INFERRED]
  public/app.js → public/app.js  _Bridges community 0 → community 3_
- `validationError()` --calls--> `ApiError`  [EXTRACTED]
  server.js → server.js  _Bridges community 8 → community 5_
- `calculateTotal()` --calls--> `validationError()`  [EXTRACTED]
  server.js → server.js  _Bridges community 5 → community 7_
- `requireInteger()` --calls--> `validationError()`  [EXTRACTED]
  server.js → server.js  _Bridges community 5 → community 9_

## Import Cycles
- None detected.

## Communities (11 total, 3 thin omitted)

### Community 0 - "app.js"
Cohesion: 0.17
Nodes (29): addDays(), computeEstimate(), dayValue(), elements, escapeHtml(), fillSelect(), formatDateLabel(), formatRange() (+21 more)

### Community 1 - "schema_and_seed.sql"
Cohesion: 0.23
Nodes (17): accommodations, customers, idx_rate_tiers_accommodation, idx_schedules_accommodation, idx_schedules_check_in, idx_schedules_customer, idx_schedules_payment, idx_schedules_payment_dates (+9 more)

### Community 2 - "package.json"
Cohesion: 0.13
Nodes (17): dependencies, dotenv@^16.4.7, express@^4.21.2, pg@^8.13.1, description, engines, node, main (+9 more)

### Community 3 - "bindEvents"
Cohesion: 0.26
Nodes (18): apiRequest(), bindEvents(), checkHealth(), formValues(), handleCustomerSubmit(), handleEditSubmit(), handleScheduleSubmit(), handleSearchInput() (+10 more)

### Community 4 - "server.js"
Cohesion: 0.15
Nodes (5): app, express, path, PAYMENT_STATUSES, PORT

### Community 5 - "validationError"
Cohesion: 0.25
Nodes (9): customerExists(), loadRateTier(), optionalString(), requireDate(), requiredString(), requireMoney(), requirePaymentStatus(), requirePhone() (+1 more)

### Community 6 - "db.js"
Cohesion: 0.50
Nodes (3): config, pool, { Pool, types }

### Community 7 - "calculateTotal"
Cohesion: 0.50
Nodes (4): calculateTotal(), dayValue(), nightsBetween(), validateBooking()

## Knowledge Gaps
- **3 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `express` connect `package.json` to `server.js`?**
  _High betweenness centrality (0.065) - this node is a cross-community bridge._
- **Are the 9 inferred relationships involving `bindEvents()` (e.g. with `handleCustomerSubmit()` and `handleDateChange()`) actually correct?**
  _`bindEvents()` has 9 INFERRED edges - model-reasoned connections that need verification._
- **Should `package.json` be split into smaller, more focused modules?**
  _Cohesion score 0.13071895424836602 - nodes in this community are weakly interconnected._
- **Why does `pg` connect `package.json` to `db.js`?**
  _High betweenness centrality (0.012) - this node is a cross-community bridge._