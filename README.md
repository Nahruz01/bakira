# 📊 Flutter Personal Financial Tracker (Template)

A robust, overflow-safe Flutter application template designed for logging transactions, budget planning, debt tracking, and spending analytics. 

Built with **SQLite (`sqflite`)** for local-first data persistence and designed with defensive UI patterns to gracefully handle dynamic text lengths, high accessibility font scaling, and various display aspect ratios.

---

## ✨ Features Included

- **💵 Transaction Logging:** Dedicated flows for logging Expenditures, Income, and Internal Transfers between accounts.
- **🎯 Financial Planner:**
  - **Wishlist Tracking:** Monitor savings goals with progress indicators.
  - **Debt Management:** Track debt payoff status and remaining balances.
  - **Monthly Budgeting:** Set spending limits per month with dynamic status indicators (`ON TRACK`, `EXCEEDED`).
- **📈 Analytics & Trends:** Auto-calculated daily/monthly averages and top spending/income highlights.
- **🛡️ Responsive & Defensive UI:** 
  - Truncated dropdown items (`TextOverflow.ellipsis`).
  - Constrained layout bounds preventing render overflow errors on small viewports or split-screen modes.

---

## 📁 Key File Structure

```text
lib/
├── core/
│   └── db_helper.dart        # SQLite database operations & queries
└── pages/
    ├── expenditure_page.dart # Add expense form
    ├── income_page.dart      # Add income form
    ├── transfer_page.dart    # Execute account-to-account transfer
    ├── planner_page.dart     # Wishlist, Debts, and Monthly Budget tab views
    └── tracker_page.dart     # Averages overview & category highlights