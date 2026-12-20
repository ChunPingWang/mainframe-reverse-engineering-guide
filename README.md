# COBOL 逆向工程文件範本與示範

> 本文件彙整 COBOL 逆向工程的文件風格建議，以及兩個示範案例：批次程式 **PENCALC**（每日逾期違約金）與 CICS 線上交易 **ACCTINQ**（放款帳戶查詢）。
> 示範程式碼為自行撰寫。**PENCALC 已用 GnuCOBOL 3.1.2 編譯並執行**；ACCTINQ、BMS 與 JCL 未執行。所有程式都**未在 z/OS 主機上驗證**，各項描述的可信程度見 [1.8 驗證等級](#18-標示每項描述的驗證等級)。
>
> **違約金的計算規則為虛構**，只用來示範逆向工程的寫法，不代表台灣銀行實務或法規，說明見 [2.1 節](#21-系統概觀)。

![看不懂的 COBOL，怎麼讓現代開發者讀得懂](images/cobol-reverse-engineering-infographic.png)

## 目錄

0. [為什麼寫這份指南](#為什麼寫這份指南)
1. [文件風格建議](#1-文件風格建議)
2. [案例一：PENCALC 逾期違約金批次](#2-案例一pencalc-逾期違約金批次)
3. [案例二：ACCTINQ 放款帳戶查詢交易](#3-案例二acctinq-放款帳戶查詢交易)
4. [兩案例的交叉對照](#4-兩案例的交叉對照)
5. [附錄：示範原始碼](#5-附錄示範原始碼)
6. [授權條款](#6-授權條款)

---

# 為什麼寫這份指南

做核心轉型的逆向工程時，文件很容易順著 COBOL 的思維寫：照著 Program 和 Paragraph 的順序，欄位沿用 `WS-`、`ACCT-` 開頭的名稱。這很自然，內容也沒有錯，但接手開發新系統的人得先學會 COBOL 才讀得懂。

這份指南的主張是**換一套描述語言**：用 C4 描述架構，用 UML 描述結構與行為，用 API 契約描述介面，用 Given/When/Then 描述規則。COBOL 名稱只留作追溯原始碼的依據。

## 同一段程式，兩種寫法

以 PENCALC 的違約金計算為例。

**COBOL 思維的寫法**

> `3000-CHECK-OVERDUE` 計算 `WS-DAYS-OVERDUE`，大於 `WS-GRACE-DAYS` 時 PERFORM `3100-SET-RATE`，再 PERFORM `3200-CALC-PENALTY` THRU `3200-EXIT`。`3200-CALC-PENALTY` 以 COMPUTE ROUNDED 計算 `WS-PENALTY`，再與 `WS-PENALTY-CAP` 比較，較大時以 MOVE 取代，最後 REWRITE `ACCT-REC`。

內容沒有錯，但讀者要先懂 COBOL，而且看不出哪些是業務規則、哪些只是實作細節。

**現代開發者看得懂的寫法**

> 正常戶逾期超過 30 天時，每日批次會計算違約金：本金 × 日利率 × 逾期天數，四捨五入到分，上限為本金的 20%。
>
> - 規則：BR-PEN-002、BR-PEN-005、BR-PEN-006（2.6 節）
> - 資料：`LoanAccount.penaltyAmount`（2.5 節）
> - 待確認：本金 5,000 萬以上時，舊系統的上限會算錯（2.7 節第 3 項）

| 現代開發者會問的問題 | COBOL 思維的文件 | 這份指南的做法 |
|---|---|---|
| 這個系統跟誰有關係？ | 程式清單 | C4 Context 圖 |
| 有哪些可獨立執行的單元和資料儲存？ | JCL、CSD、檔案清單 | C4 Container 圖 |
| 核心的業務概念是什麼？ | Copybook 欄位表 | UML 類別圖、詞彙表 |
| 我要呼叫什麼、會拿到什麼？ | BMS 畫面規格 | API 契約 |
| 規則是什麼、怎麼測？ | Paragraph 說明 | Given/When/Then、測試案例 |
| 哪些行為不能漏掉？ | 通常沒有寫 | 隱性行為清單、驗證等級 |

## 怎麼讀

| 你的角色 | 建議先看 |
|---|---|
| 現代應用程式開發者 | 1.2 節的 C4 圖 → 1.4 節的類別圖 → 2.6、3.3、3.7 節 |
| COBOL／主機人員 | 1.1 節概念對照表 → 2.4、3.5 節 → 檢查 2.7、3.8 節是否正確 |
| 業務或稽核人員 | 2.6、3.7 節的規則 → 2.12、3.12 節的待確認事項 |
| 架構師、專案經理 | 1.2、1.8、1.9 節 → 第 4 章 |

---

# 1. 文件風格建議

核心原則：**用現代開發者已經熟悉的概念和格式來描述 COBOL 系統，不要照著 COBOL 的程式結構逐段翻譯。**

## 1.1 先附一張概念對照表

| COBOL／大型主機 | 現代對應概念 |
|---|---|
| Program（PROGRAM-ID） | Service / Module / Class |
| PARAGRAPH / SECTION | Method / Function |
| PERFORM | 呼叫函式 |
| COPYBOOK | DTO / Schema / 共用 Model |
| WORKING-STORAGE | 模組層級的狀態（類似全域變數） |
| LINKAGE SECTION | 函式參數 / Request 物件 |
| CICS Transaction | API Endpoint / Request Handler |
| BMS Map | UI 畫面 / View |
| JCL Job / Step | Batch Pipeline / DAG（類似 Airflow、Step Functions） |
| VSAM KSDS | Key-Value Store / 有索引的資料表 |
| DB2 | 關聯式資料庫 |
| PIC S9(7)V99 COMP-3 | `Decimal(9,2)`（packed decimal） |
| REDEFINES | Union type / 多型資料結構 |
| OCCURS DEPENDING ON | 變動長度陣列 |
| 88-level | Enum / Boolean 常數 |

## 1.2 用 C4 Model 分層描述架構

C4 由粗到細分四層，讀者可以停在自己需要的那一層。

| 層級 | 回答的問題 | 大型主機上對應什麼 | 主要讀者 |
|---|---|---|---|
| 1. Context | 系統跟哪些人、哪些系統往來？ | 使用單位、外部系統、檔案交換 | 所有人 |
| 2. Container | 有哪些可執行的單元和資料儲存？ | CICS 交易、批次 Job、VSAM、DB2、MQ | 架構師、開發者、維運 |
| 3. Component | 單元裡有哪些職責？ | 依**業務職責**分組的 Paragraph 或副程式 | 開發者 |
| 4. Code | 關鍵部分怎麼實作？ | 只針對關鍵程式，用 UML 類別圖 | 開發者 |

> C4 的 Container 是「可獨立執行或儲存資料的單元」，不是 Docker container。

以下用本指南的兩個案例示範。COBOL 名稱放在括號裡，只作為追溯用。

### 第 1 層：Context

```mermaid
flowchart TB
    TELLER["<b>分行櫃員</b><br/>[人員]<br/>查詢帳戶與應繳金額"]
    OPS["<b>營運／催收人員</b><br/>[人員]<br/>檢視違約金與例外"]
    SYS["<b>放款帳戶系統</b><br/>[軟體系統]<br/>計算逾期違約金、提供帳戶查詢"]
    SCHED["<b>排程系統</b><br/>[外部系統]"]
    EOD["<b>日終入帳</b><br/>[外部系統]"]
    AUD["<b>稽核</b><br/>[外部系統]"]
    TELLER -->|"查詢帳戶"| SYS
    SYS -->|"提供違約金報表"| OPS
    SCHED -->|"每營業日 23:30 啟動批次"| SYS
    EOD -->|"必須先完成"| SYS
    SYS -->|"送出異常查詢紀錄"| AUD
    classDef person fill:#1e3a8a,color:#fff,stroke:#1e3a8a
    classDef system fill:#2563eb,color:#fff,stroke:#2563eb
    classDef ext fill:#64748b,color:#fff,stroke:#64748b
    class TELLER,OPS person
    class SYS system
    class SCHED,EOD,AUD ext
```

### 第 2 層：Container

```mermaid
flowchart TB
    TELLER["<b>分行櫃員</b><br/>[人員]"]
    OPS["<b>營運／催收人員</b><br/>[人員]"]
    SCHED["<b>排程系統</b><br/>[外部系統]"]
    subgraph SYS["放款帳戶系統"]
        INQ["<b>帳戶查詢</b><br/>[線上應用：CICS／COBOL]<br/>（ACCTINQ）"]
        PEN["<b>違約金批次</b><br/>[批次應用：JCL／COBOL]<br/>（PENCALCJ、PENCALC）"]
        AUDQ[("<b>稽核佇列</b><br/>[佇列：CICS TD Queue]")]
        DB[("<b>放款帳戶主檔</b><br/>[資料儲存：VSAM KSDS]")]
        BK[("<b>主檔備份</b><br/>[資料儲存：GDG]")]
        RPT[("<b>違約金報表</b><br/>[檔案：GDG]")]
    end
    TELLER -->|"輸入帳號 [3270]"| INQ
    SCHED -->|"啟動"| PEN
    INQ -->|"連續查無 3 次時寫入"| AUDQ
    INQ -->|"讀取"| DB
    PEN -->|"讀取、更新違約金"| DB
    PEN -->|"執行前備份"| BK
    PEN -->|"產出"| RPT
    RPT --> OPS
    classDef person fill:#1e3a8a,color:#fff,stroke:#1e3a8a
    classDef app fill:#2563eb,color:#fff,stroke:#2563eb
    classDef store fill:#dbeafe,color:#1e3a8a,stroke:#2563eb
    classDef ext fill:#64748b,color:#fff,stroke:#64748b
    class TELLER,OPS person
    class INQ,PEN app
    class DB,BK,RPT,AUDQ store
    class SCHED ext
```

這張圖直接看得出最重要的架構問題：**兩個應用程式共用同一個資料儲存**，拆服務時要先決定誰擁有資料（見第 4 章）。

### 第 3 層：Component（違約金批次）

```mermaid
flowchart TB
    subgraph PEN["違約金批次"]
        RUN["<b>批次控制</b><br/>逐筆處理帳戶、統計、回報結果"]
        ELI["<b>計收資格判斷</b><br/>正常戶，且超過免收違約金期間"]
        RATE["<b>利率決定</b><br/>依帳戶類型"]
        CALC["<b>違約金計算</b><br/>公式、捨入、上限"]
        REP["<b>結果輸出</b><br/>報表明細與例外"]
    end
    DB[("放款帳戶主檔")]
    RPT[("違約金報表")]
    RUN -->|"讀取"| DB
    RUN --> ELI
    ELI --> RATE
    ELI --> CALC
    CALC -->|"更新違約金"| DB
    CALC --> REP
    REP --> RPT
```

| Component | 業務規則 | 追溯到 COBOL |
|---|---|---|
| 批次控制 | BR-PEN-007 | `0000-MAIN`、`1000-INIT`、`8000-READ-ACCT`、`9000-TERM` |
| 計收資格判斷 | BR-PEN-001、002 | `2000-PROCESS`、`3000-CHECK-OVERDUE` |
| 利率決定 | BR-PEN-004 | `3100-SET-RATE` |
| 違約金計算 | BR-PEN-003、005、006、008 | `3200-CALC-PENALTY` |
| 結果輸出 | — | `3200-CALC-PENALTY` 後段、`7000-WRITE-ERROR` |

Component 依**職責**劃分，不是一個 Paragraph 對一個方塊。例如 `3200-CALC-PENALTY` 同時負責計算、更新和輸出，在這裡就拆成不同職責。第 4 層的類別圖見 1.4 節。

## 1.3 介面寫成 API 契約

- 每個 CICS 交易寫成類似 OpenAPI 的格式：輸入、輸出、錯誤碼。
- Copybook 轉成 JSON Schema 或 TypeScript／Java class，並註明原始欄位名稱、長度、型別、offset。

## 1.4 用 UML 描述結構與行為，不要貼程式碼

C4 回答「系統由什麼組成」，UML 回答「內部長什麼樣、怎麼運作」。不需要畫滿所有 UML 圖，依問題挑選：

| 想說明什麼 | 用哪種圖 | 取代的 COBOL 資料 | 本指南的範例 |
|---|---|---|---|
| 業務概念與關係 | 類別圖 | Copybook、88-level | 本節下方 |
| 線上交易的呼叫順序 | 時序圖 | `EXEC CICS` 指令、COMMAREA | 3.4 節 |
| 狀態如何變化 | 狀態圖 | `EVALUATE`、旗標變數 | 3.4 節 |
| 判斷邏輯與處理步驟 | 活動圖（Mermaid 用流程圖表示） | `IF`、`PERFORM`、`GO TO` | 2.4 節 |
| 批次步驟與相依關係 | 活動圖或 DAG | JCL Step、`COND` | 2.3 節 |

建議用 **Mermaid**，跟 Markdown 一起放在 Git 裡做版本控管。

### 範例：領域模型（類別圖）

這是從兩支程式整理出的**業務概念**，不是把 Copybook 逐欄照搬，所以沒有 `FILLER`，違約金政策也獨立成一個概念。

```mermaid
classDiagram
    class LoanAccount {
        +String accountNo
        +AccountStatus status
        +AccountType accountType
        +Decimal principal
        +Date dueDate
        +Decimal penaltyAmount
        +Date lastCalculatedDate
        +daysOverdue(asOf) int
        +totalDue() Decimal
    }
    class PenaltyPolicy {
        +int graceDays = 30
        +Decimal capRatio = 20%
        +dailyRate(type) Decimal
        +calculate(account, asOf) PenaltyResult
    }
    class PenaltyResult {
        +Decimal amount
        +boolean capped
        +String remark
    }
    class InquirySession {
        +String lastAccountNo
        +int consecutiveNotFound
        +isLimitReached() boolean
    }
    class AccountStatus {
        <<enumeration>>
        ACTIVE
        CLOSED
        FROZEN
        UNKNOWN
    }
    class AccountType {
        <<enumeration>>
        PERSONAL
        BUSINESS
        OTHER
    }
    LoanAccount --> AccountStatus
    LoanAccount --> AccountType
    PenaltyPolicy ..> LoanAccount : 評估
    PenaltyPolicy ..> PenaltyResult : 產生
    InquirySession ..> LoanAccount : 查詢
```

## 1.5 業務規則跟技術實作分開寫

用 **Given / When / Then** 寫成業務規則目錄，並附原始碼位置：

> **BR-PEN-005 違約金公式與捨入**<br>
> Given 正常戶，逾期天數 > 30<br>
> When 執行每日違約金批次<br>
> Then 違約金 = 本金 × 日利率 × 逾期天數，四捨五入到小數第 2 位<br>
> *來源：`PENCALC.cbl`，`3200-CALC-PENALTY`，第 118–119 行*

好處：可以直接轉成單元測試；業務人員也看得懂；每條規則都追得到原始碼。

## 1.6 用領域語言命名

- 把 `WS-CUST-BAL-AMT` 這類欄位名整理成**詞彙表**。
- 依業務領域（Bounded Context）組織文件，不要依 Program 名稱排序。（本指南為了教學，第 2、3 章以程式為單位示範；實際專案請用 1.9 節的結構。）

## 1.7 主動標出隱性行為和風險

- 定點小數運算、捨入規則（ROUNDED）、溢位截斷（ON SIZE ERROR）。
- EBCDIC 排序跟 ASCII 不同。
- 用 REDEFINES 共用同一塊記憶體的欄位。
- 隱性的共用狀態、GO TO 造成的非結構化流程。
- 死碼（dead code）。

## 1.8 標示每項描述的驗證等級

逆向工程文件最常見的錯誤，是把推論寫成事實。每條規則和隱性行為都要標示依據：

| 標記 | 意義 | 使用時機 |
|---|---|---|
| 〔已執行〕 | 實際執行過程式，結果符合 | 可直接當成等價測試的基準。本文件指 GnuCOBOL，上線前仍要在主機上重跑 |
| 〔程式碼〕 | 直接讀原始碼可以確認，但沒有執行 | 需補測試 |
| 〔待驗證〕 | 取決於平台行為、編譯選項或執行環境 | **不可直接當成需求**，要先在主機上確認 |

## 1.9 建議的文件結構

```
docs/
├── 00-overview.md          # 系統目的、C4 Context 圖、概念對照表
├── 01-architecture.md      # C4 Container／Component 圖
├── 02-domains/
│   ├── account/
│   │   ├── api-contracts.md    # CICS 交易 → API 契約
│   │   ├── data-models.md      # Copybook → UML 類別圖、Schema
│   │   ├── business-rules.md   # Given/When/Then
│   │   └── flows.md            # UML 時序圖、狀態圖、活動圖
│   └── settlement/
├── 03-batch-jobs.md        # JCL → DAG
├── 04-data-stores.md       # DB2 / VSAM 對照
├── 05-glossary.md          # 領域詞彙表
└── 06-gotchas.md           # 隱性行為與風險
```

## 1.10 資訊圖摘要

完整圖檔見[本文件開頭](images/cobol-reverse-engineering-infographic.png)。

| 區塊 | 重點 |
|---|---|
| ① 整理前 | 程式還在跑，卻沒人看得懂：要先學 COBOL、JCL、CICS；規則散在各段落；不知道哪些行為不能漏掉。2 支程式、5 個原始檔。逐段翻譯只會得到「看得懂的 COBOL」。 |
| ② 4 個做法 | 概念對照表／API 契約／Given-When-Then／用 C4 與 UML 圖表，不貼程式碼 |
| ③ 結果與提醒 | 16 條業務規則、31 個測試案例、2 份 Java 參考寫法。業務人員也能幫忙確認；能驗證新舊系統是否等價；不必等上線才發現隱性行為。 |
| 最容易漏掉 | 本金剛好 5,000 萬時違約金算成 0；上限無條件捨去而違約金四捨五入；查無帳號時畫面殘留上一筆金額；失敗次數限制重新進入交易就歸零 |

**重點**：不是翻譯，是讓人看見「藏在程式裡的決定」。

---

# 2. 案例一：PENCALC 逾期違約金批次

示範原始碼：`src/PENCALC.cbl`（180 行）、`copy/ACCTREC.cpy`、`jcl/PENCALCJ.jcl`。

## 2.1 系統概觀

PENCALC 每個營業日晚上跑一次，掃過整個放款帳戶主檔，替逾期超過 30 天的正常戶算出違約金，寫回主檔，並產出違約金報表。用現代的說法，它是一支 **Nightly batch job**。

```mermaid
flowchart LR
    SCHED["排程系統<br/>每營業日 23:30"] --> JOB["PENCALCJ<br/>每日違約金批次"]
    JOB <--> MASTER[("放款帳戶主檔<br/>PROD.ACCT.MASTER<br/>VSAM KSDS")]
    JOB --> BKUP[("主檔備份<br/>GDG")]
    JOB --> RPT[("違約金報表<br/>PROD.PENALTY.RPT<br/>GDG")]
    RPT --> OPS["營運／催收單位"]
    EOD["日終入帳批次"] -. 必須先完成 .-> JOB
```

> **業務規則為虛構**：本案例以「本金 × 日利率 × 逾期天數，上限為本金 20%」計算違約金，也沒有計算利息和遲延利息。台灣的做法不同，例如消費性無擔保貸款按期計收違約金時，逾期 6 個月以內按原借款利率的 10%、超過 6 個月的部分按 20%，每次違約最多連續收 9 期（見金管會「消費性無擔保貸款定型化契約應記載事項」第 7 條）。實際專案請以契約和現行法規為準。

## 2.2 概念對照表

| COBOL／大型主機 | 這支程式裡的實例 | 現代對應 |
|---|---|---|
| JCL Job | `PENCALCJ` | Pipeline／DAG |
| JCL Step | `STEP010`～`STEP030` | Pipeline 中的 Task |
| `COND=` 參數 | `COND=(0,NE,STEP010)` | Task 的執行條件 |
| Program | `PENCALC` | Batch Job 類別／Service |
| Paragraph | `3200-CALC-PENALTY` | Method |
| `PERFORM ... THRU` | `3200-CALC-PENALTY THRU 3200-EXIT` | 呼叫 Method，裡面用 `GO TO` 做 early return |
| Copybook | `ACCTREC` | Entity／DTO |
| VSAM KSDS | `PROD.ACCT.MASTER` | 以帳號為 Primary Key 的資料表 |
| `READ NEXT` + `REWRITE` | `8000-READ-ACCT` | Cursor 逐筆讀取 + `UPDATE` |
| GDG `(+1)` | `PROD.ACCT.MASTER.BKUP(+1)` | 自動編版本的備份 |
| `&&PENRPT` | 暫存報表檔 | Pipeline 步驟間的暫存 artifact |
| 88-level | `ACCT-ACTIVE` | Enum |
| `PIC S9(9)V99 COMP-3` | `ACCT-PRINCIPAL` | `BigDecimal`／`Decimal(11,2)` |
| `RETURN-CODE` | 0／4／16 | 行程的 Exit code |
| `WORKING-STORAGE` | `WS-*` 變數 | 類別的 instance 欄位 |

## 2.3 批次流程（JCL → DAG）

```mermaid
flowchart TD
    S1["STEP010 備份主檔<br/>IDCAMS REPRO → BKUP(+1)"] -->|"RC = 0"| S2["STEP020 計算違約金<br/>PENCALC"]
    S1 -->|"RC ≠ 0"| SKIP["STEP020 略過<br/>主檔未變動"]
    SKIP -->|"COND 不成立，仍嘗試執行"| STOP1(["STEP030 找不到 &amp;&amp;PENRPT<br/>Job 失敗"])
    S2 -->|"RC ≤ 4"| S3["STEP030 排序報表<br/>例外在前，再依帳號"]
    S2 -->|"RC > 4"| STOP2(["跳過報表<br/>需人工處理"])
    S3 --> OUT[("PROD.PENALTY.RPT(+1)")]
```

| Step | 做什麼 | 輸入 | 輸出 | 執行條件 | 失敗時 |
|---|---|---|---|---|---|
| STEP010 | 備份主檔 | `PROD.ACCT.MASTER` | `PROD.ACCT.MASTER.BKUP(+1)` | 無 | 直接重跑整個 Job |
| STEP020 | 計算違約金並更新主檔 | 主檔（`DISP=OLD`，獨占） | 主檔（in-place 更新）、`&&PENRPT` | STEP010 RC = 0，否則略過 | 見下方「重跑方式」 |
| STEP030 | 排序報表 | `&&PENRPT` | `PROD.PENALTY.RPT(+1)` | STEP020 RC ≤ 4，**或 STEP020 被略過** | 暫存檔已刪，需從 STEP020 重跑 |

**STEP030 的 `COND` 有漏洞**：`COND=(4,LT,STEP020)` 只檢查 STEP020。依 [IBM JCL Reference](https://www.ibm.com/support/knowledgecenter/en/SSLTBW_2.3.0/com.ibm.zos.v2r3.ieab600/xexcond.htm)，`COND` 參照已略過的步驟時，該測試視為不成立，所以 STEP010 失敗後 STEP030 仍會嘗試執行，預期因為找不到 `&&PENRPT` 而失敗〔待驗證〕。建議改成：

```jcl
//STEP030  EXEC PGM=SORT,COND=((0,NE,STEP010),(4,LT,STEP020))
```

`jcl/PENCALCJ.jcl` 保留原樣，因為它是被分析的舊系統。

**重跑方式**：違約金每次從到期日重新完整計算，不是累加（見 BR-PEN-007）。

| 情況 | 做法 |
|---|---|
| 同一個日曆日內重跑 | 直接從 STEP020 重跑，結果相同，不需要先還原備份 |
| 跨過午夜才重跑 | **結果不同**：程式取系統日期，逾期天數會多 1 天。Job 在 23:30 啟動，很容易發生。例：本金 100,000.00、個人貸款，違約金從 2,250.00 變成 2,300.00〔已執行〕 |
| 要回到完全沒跑過的狀態 | 用備份還原。Job 結束後，這次的備份是 `BKUP(0)`，不是 `BKUP(+1)` |
| 已經重跑過整個 Job | `BKUP(0)` 是第二次執行前的備份，可能已含部分更新；要還原到最初狀態須用 `BKUP(-1)` |

## 2.4 程式結構

> 這一節用來追溯原始碼。只想了解業務行為，請直接看本節最後的判斷流程圖和 2.6 節。

```mermaid
flowchart TD
    M["0000-MAIN<br/>run()"] --> I["1000-INIT<br/>init()"]
    M --> P["2000-PROCESS<br/>processAccount()"]
    M --> T["9000-TERM<br/>finish()"]
    I --> R["8000-READ-ACCT<br/>readNext()"]
    P --> C["3000-CHECK-OVERDUE<br/>checkOverdue()"]
    P --> R
    C --> SR["3100-SET-RATE<br/>resolveDailyRate()"]
    C --> CP["3200-CALC-PENALTY<br/>calculatePenalty()"]
    CP --> E["7000-WRITE-ERROR<br/>reportError()"]
    DEAD["4000-CALC-COMPOUND<br/>（死碼，沒有任何呼叫）"]
    style DEAD stroke-dasharray: 5 5
```

| Paragraph | 行號 | 建議的現代命名 | 職責 |
|---|---:|---|---|
| `0000-MAIN` | 71–75 | `run()` | 主流程 |
| `1000-INIT` | 77–88 | `init()` | 取得執行日、開檔、讀第一筆 |
| `2000-PROCESS` | 90–95 | `processAccount()` | 計數，只有正常戶才往下處理 |
| `3000-CHECK-OVERDUE` | 97–105 | `checkOverdue()` | 算逾期天數，判斷是否超過免收違約金期間 |
| `3100-SET-RATE` | 107–115 | `resolveDailyRate()` | 依帳戶類型決定日利率 |
| `3200-CALC-PENALTY` | 117–150 | `calculatePenalty()` | 算違約金、套用上限、寫回主檔、寫報表 |
| `4000-CALC-COMPOUND` | 153–156 | （建議刪除） | 以複利計算違約金，沒有任何地方呼叫 |
| `7000-WRITE-ERROR` | 158–163 | `reportError()` | 寫例外報表行、累加錯誤數 |
| `8000-READ-ACCT` | 165–168 | `readNext()` | 讀下一筆 |
| `9000-TERM` | 170–180 | `finish()` | 關檔、印統計、設定 Exit code |

```mermaid
flowchart TD
    A["讀取一筆帳戶"] --> B{"狀態 = ACTIVE？"}
    B -->|"否"| Z["略過"]
    B -->|"是"| C["逾期天數 = 執行日 − 到期日"]
    C --> D{"逾期天數 > 30？"}
    D -->|"否"| Z
    D -->|"是"| E["依帳戶類型決定日利率"]
    E --> F["違約金 = 本金 × 日利率 × 逾期天數<br/>四捨五入到小數 2 位"]
    F --> G{"溢位？"}
    G -->|"是"| ERR["寫例外報表：SIZE ERROR<br/>主檔不更新"]
    G -->|"否"| H{"違約金 > 本金 × 20%？"}
    H -->|"是"| I["違約金 = 上限<br/>備註 CAPPED 20 PCT"]
    H -->|"否"| J["違約金不變"]
    I --> K["寫回主檔：違約金、計算日"]
    J --> K
    K --> L["寫報表明細"]
```

## 2.5 資料模型

### 帳戶主檔（Copybook `ACCTREC`，固定長度 60 bytes）

| 原始欄位 | 現代欄位名 | 型別 | Offset | 長度（bytes） | COBOL 定義 | 說明 |
|---|---|---|---:|---:|---|---|
| `ACCT-NO` | `accountNo` | `string(10)` | 1 | 10 | `PIC X(10)` | 帳號，主鍵 |
| `ACCT-STATUS` | `status` | `enum` | 11 | 1 | `PIC X(01)` | `A`=ACTIVE、`C`=CLOSED、`F`=FROZEN，其他值對應 UNKNOWN |
| `ACCT-TYPE` | `accountType` | `enum` | 12 | 2 | `PIC X(02)` | `PL`=個人貸款、`BL`=企業貸款，其他值對應 OTHER 並保留原始代碼 |
| `ACCT-PRINCIPAL` | `principal` | `decimal(11,2)` | 14 | 6 | `PIC S9(9)V99 COMP-3` | 本金 |
| `ACCT-DUE-DATE` | `dueDate` | `date` | 20 | 8 | `PIC 9(08)` | 到期日，`YYYYMMDD` |
| `ACCT-PENALTY-AMT` | `penaltyAmount` | `decimal(9,2)` | 28 | 5 | `PIC S9(7)V99 COMP-3` | 目前違約金（每次覆蓋） |
| `ACCT-LAST-CALC-DATE` | `lastCalculatedDate` | `date` | 33 | 8 | `PIC 9(08)` | 最後計算日 |
| `FILLER` | — | — | 41 | 20 | `PIC X(20)` | 保留欄位 |

Offset 從 1 起算。COMP-3 長度：位數 ÷ 2 + 1，無條件捨去。

```typescript
/** 對應 Copybook ACCTREC（VSAM KSDS, LRECL=60） */
interface LoanAccount {
  accountNo: string;            // ACCT-NO            PIC X(10)，主鍵
  status: AccountStatus;        // ACCT-STATUS        88-level
  accountType: AccountType;     // ACCT-TYPE          88-level，無法辨識時為 OTHER
  accountTypeCode: string;      // ACCT-TYPE          PIC X(02)，原始代碼
  principal: Decimal;           // ACCT-PRINCIPAL     S9(9)V99 COMP-3
  dueDate: LocalDate;           // ACCT-DUE-DATE      9(08) YYYYMMDD
  penaltyAmount: Decimal;       // ACCT-PENALTY-AMT   S9(7)V99 COMP-3
  lastCalculatedDate: LocalDate;// ACCT-LAST-CALC-DATE 9(08)
}
enum AccountStatus { ACTIVE = "A", CLOSED = "C", FROZEN = "F", UNKNOWN = "?" }
enum AccountType   { PERSONAL = "PL", BUSINESS = "BL", OTHER = "?" }
```

### 報表格式（`PENRPT`，LRECL=80）

| 欄位 | Offset | 長度 | 格式 | 說明 |
|---|---:|---:|---|---|
| 帳號 | 1 | 10 | `X(10)` | |
| 逾期天數 | 13 | 5 | `ZZZZ9` | 前面補空白 |
| 違約金 | 20 | 13 | `Z,ZZZ,ZZ9.99-` | 含千分位，負數符號放尾端 |
| 備註 | 35 | 20 | `X(20)` | 空白、`CAPPED 20 PCT`、`SIZE ERROR`、`REWRITE FAILED` |

## 2.6 業務規則目錄

以下規則的 When 都是「執行每日違約金批次」。「正常戶」指狀態為 `A`（ACTIVE）的帳戶。

**BR-PEN-001 只處理正常戶** 〔已執行〕
- Given 帳戶狀態不是 `A`（CLOSED、FROZEN，或任何無法辨識的值）
- Then 不計算違約金，主檔維持原值，包括上一次的違約金
- *來源：`2000-PROCESS`，第 92 行*

**BR-PEN-002 逾期 30 天內免收違約金** 〔已執行〕
- Given 正常戶，逾期天數 ≤ 30
- Then 不計算違約金，主檔維持原值
- *判斷式是 `>`，所以剛好第 30 天不計收，第 31 天開始計收*
- *來源：`3000-CHECK-OVERDUE`，第 102 行*

**BR-PEN-003 違約金從到期日起算，不扣除免收期間** 〔已執行〕
- Given 正常戶，逾期 31 天
- Then 計收天數為 31 天，不是 1 天
- *來源：`3200-CALC-PENALTY`，第 118–119 行*

**BR-PEN-004 日利率依帳戶類型決定** 〔已執行〕
- Given 正常戶，逾期天數 > 30
- Then 日利率依類型為：PL（個人貸款）0.05%；BL（企業貸款）0.03%；其他值 0.05%（比照個人貸款）
- *「其他值」是隱性規則，需業務確認*
- *來源：`3100-SET-RATE`，第 107–115 行*

**BR-PEN-005 違約金公式與捨入** 〔已執行〕
- Given 正常戶，逾期天數 > 30
- Then 違約金 = 本金 × 日利率 × 逾期天數，**四捨五入**到小數第 2 位
- *來源：第 118–119 行（`ROUNDED`）*

**BR-PEN-006 違約金上限為本金 20%** 〔已執行〕
- Given 違約金計算結果 > 本金 × 20%，且違約金沒有溢位（見 BR-PEN-008）
- Then 違約金 = 本金 × 20%，報表備註「CAPPED 20 PCT」
- 上限是**無條件捨去**，不是四捨五入
- *本金 ≥ 50,000,000.00 時，舊系統因欄位截斷而不符合本規則，見 2.7 節第 3 項*
- *來源：第 126–133 行*

**BR-PEN-007 違約金每次重新計算並覆蓋** 〔已執行〕
- Given 帳戶當天已計算過違約金
- When 在同一個日曆日再次執行
- Then 主檔的違約金欄位直接覆蓋，不累加，兩次結果相同（冪等）
- *來源：第 135 行（`MOVE`，不是 `ADD`）*

**BR-PEN-008 溢位的帳戶不更新** 〔已執行〕
- Given 套用上限**之前**的違約金超過 9,999,999.99
- Then 該帳戶不更新主檔，保留上一次違約金，報表記一筆 SIZE ERROR，Job 結束碼為 4
- *來源：第 118–124 行*

## 2.7 隱性行為與風險

1. **執行日取的是系統日期，不是營業日**〔已執行〕：`ACCEPT ... FROM DATE`（第 78 行）。延遲到午夜後或隔天補跑，逾期天數會多 1 天。建議改成營業日參數。
2. **上限計算是無條件捨去**〔已執行〕：第 126 行 `COMPUTE WS-PENALTY-CAP = ACCT-PRINCIPAL * 0.20` 沒有 `ROUNDED`。本金 100.03 → 上限 20.006 → COBOL 得到 **20.00**；Java `setScale(2, HALF_UP)` 會得到 20.01，差 0.01。
3. **上限欄位太小，會靜默截斷高位數（Bug）**〔已執行〕：`WS-PENALTY-CAP` 是 `S9(7)V99`（最大 9,999,999.99），但本金最大到 999,999,999.99。**本金 ≥ 50,000,000.00** 時，高位數被截掉，且沒有 `ON SIZE ERROR`。以個人貸款、逾期 100 天為例：

   | 本金 | 正確違約金 | 正確上限 | 截斷後的上限 | 舊系統寫入的違約金 |
   |---:|---:|---:|---:|---:|
   | 49,999,999.99 | 2,500,000.00 | 9,999,999.99 | 9,999,999.99 | 2,500,000.00 |
   | 50,000,000.00 | 2,500,000.00 | 10,000,000.00 | **0.00** | **0.00** |
   | 60,000,000.00 | 3,000,000.00 | 12,000,000.00 | **2,000,000.00** | **2,000,000.00** |

4. **用 GO TO 做 early return**〔程式碼〕：能這樣用，是因為呼叫端寫了 `PERFORM ... THRU 3200-EXIT`。拿掉 `THRU` 會造成不可預期的流程。
5. **共用狀態**〔程式碼〕：`RD-REMARK` 在 `WORKING-STORAGE`，整個執行期間共用，改寫時要改成每筆各自的區域變數。
6. **無效的到期日會被寫入 20% 違約金**〔已執行，z/OS 待驗證〕：到期日為 `00000000` 時，`INTEGER-OF-DATE` 在 GnuCOBOL 回傳 0，逾期天數變成 55,580（`S9(05)` 截斷後的值），違約金直接封頂。例：本金 100,000.00 寫入 20,000.00，而且這筆不計入錯誤數，結束碼看不出來。z/OS 上的結果取決於編譯器版本和 `TRUNC` 選項。建議先做資料品質剖析，新系統要明確驗證。
7. **死碼**〔程式碼〕：`4000-CALC-COMPOUND`（以複利計算違約金）沒有任何呼叫，註解「PENDING APPROVAL」，建議確認後刪除。
8. **EBCDIC 排序**〔待驗證〕：STEP030 的 `CH` 排序依 EBCDIC，字母排在數字前面，跟 ASCII 相反。目前的鍵是英文備註和帳號，只要帳號都是數字，影響有限；若帳號含字母，報表比對時要注意。
9. **獨占鎖定**〔待驗證〕：STEP020 用 `DISP=OLD`，執行期間其他 Job 不能存取主檔。若 CICS 還開著這個檔案，Job 會等待，所以 CICS 必須先關檔。這份 JCL 沒有關檔步驟，要確認由誰負責。
10. **先檢查溢位，才套用上限**〔已執行〕：本金 40,000,000.00、個人貸款、逾期 500 天，違約金 10,000,000.00 超過欄位大小，變成 SIZE ERROR 而不更新；照業務規則應封頂為 8,000,000.00。逾期天數只會增加，所以這類帳戶之後每天都會失敗。
11. **本金為負時，違約金變成本金的 20%**〔已執行〕：本金 -100,000.00、個人貸款、逾期 45 天，違約金 -2,250.00「大於」上限 -20,000.00，結果寫入 -20,000.00。需確認主檔是否可能有負本金（例如溢繳）。
12. **舊違約金不會清除**〔已執行〕：帳戶結清、凍結，或到期日更新後不再逾期，PENCALC 都不會把 `ACCT-PENALTY-AMT` 歸零，而 ACCTINQ 仍會把它加進應繳總額（凍結戶除外，金額會遮罩）。需確認是否由其他程式清除。
13. **讀檔錯誤可能造成無窮迴圈**〔程式碼〕：`8000-READ-ACCT`（第 165–168 行）只處理 `AT END`，沒有檢查其他 `FILE STATUS`。讀取失敗時 `END-OF-FILE` 不會成立，主迴圈不會結束。報表檔的 `OPEN` 和 `WRITE` 也沒有檢查狀態。

## 2.8 結束碼

| 結束碼 | 意義 | 觸發條件 | 後續影響 |
|---:|---|---|---|
| 0 | 全部成功 | 沒有例外 | 執行 STEP030 |
| 4 | 部分失敗 | 至少一筆 SIZE ERROR 或 REWRITE FAILED | 仍執行 STEP030，需人工檢視報表 |
| 16 | 嚴重錯誤 | 主檔開檔失敗 | 跳過 STEP030，Job 失敗 |

結束碼 0 不代表資料都正確：無效到期日、上限截斷、負本金都不會反映在結束碼上。

## 2.9 測試案例（執行日假設為 2026-12-18）

「預期違約金」是**舊系統的實際行為**。17 個案例都已用 GnuCOBOL 3.1.2 執行，結果相符。

| # | 對應規則 | 狀態 | 類型 | 本金 | 逾期天數 | 預期違約金 | 預期備註 |
|---:|---|---|---|---:|---:|---:|---|
| 1 | BR-PEN-001、隱性行為 12 | CLOSED | PL | 100,000.00 | 45 | 不更新 | — |
| 2 | BR-PEN-002 | ACTIVE | PL | 100,000.00 | 30 | 不更新 | — |
| 3 | BR-PEN-003、005 | ACTIVE | PL | 100,000.00 | 31 | 1,550.00 | 空白 |
| 4 | BR-PEN-005 | ACTIVE | PL | 100,000.00 | 45 | 2,250.00 | 空白 |
| 5 | BR-PEN-004 | ACTIVE | BL | 100,000.00 | 45 | 1,350.00 | 空白 |
| 6 | BR-PEN-004 | ACTIVE | XX | 100,000.00 | 45 | 2,250.00 | 空白 |
| 7 | BR-PEN-006 | ACTIVE | PL | 10,000.00 | 500 | 2,000.00 | CAPPED 20 PCT |
| 8 | 隱性行為 2 | ACTIVE | PL | 100.03 | 1,000 | 20.00 | CAPPED 20 PCT |
| 9 | 隱性行為 3（Bug） | ACTIVE | PL | 60,000,000.00 | 100 | 2,000,000.00 | CAPPED 20 PCT |
| 10 | BR-PEN-008 | ACTIVE | PL | 500,000,000.00 | 50 | 不更新 | SIZE ERROR |
| 11 | 隱性行為 3（Bug） | ACTIVE | PL | 50,000,000.00 | 100 | 0.00 | CAPPED 20 PCT |
| 12 | 隱性行為 10 | ACTIVE | PL | 40,000,000.00 | 500 | 不更新 | SIZE ERROR |
| 13 | 隱性行為 6 | ACTIVE | PL | 100,000.00 | 到期日 `00000000` | 20,000.00 | CAPPED 20 PCT |
| 14 | 隱性行為 11 | ACTIVE | PL | -100,000.00 | 45 | -20,000.00 | CAPPED 20 PCT |
| 15 | BR-PEN-001 | FROZEN | PL | 100,000.00 | 45 | 不更新 | — |
| 16 | BR-PEN-007 | ACTIVE | PL | 100,000.00 | 45，同一天執行兩次 | 2,250.00 | 空白 |
| 17 | 2.8 節 | — | — | 主檔不存在 | — | 無輸出 | 結束碼 16 |

新系統若修正這些行為，預期結果會不同，做等價比對時要列為**預期差異**：

| # | 舊系統 | 修正後 |
|---:|---|---|
| 9 | 2,000,000.00 | 3,000,000.00 |
| 11 | 0.00 | 2,500,000.00 |
| 12 | SIZE ERROR，不更新 | 8,000,000.00（封頂） |
| 13 | 20,000.00 | 拒絕處理，列入例外 |
| 14 | -20,000.00 | 待業務確認 |

`REWRITE FAILED` 和讀檔錯誤需要模擬檔案錯誤，尚未測試。

## 2.10 現代化參考實作（Java）

這份寫法修正了上限截斷（案例 9、11）和無效到期日（案例 13），其餘行為與舊系統相同，包括「先檢查溢位、後套上限」（案例 12）。

```java
enum AccountStatus { ACTIVE, CLOSED, FROZEN, UNKNOWN }   // UNKNOWN：不是 A／C／F
enum AccountType { PERSONAL, BUSINESS, OTHER }           // OTHER：不是 PL／BL，原始代碼另存

public final class PenaltyCalculator {

    static final int GRACE_DAYS = 30;
    static final BigDecimal CAP_RATIO = new BigDecimal("0.20");
    static final BigDecimal MAX_PENALTY = new BigDecimal("9999999.99"); // S9(7)V99

    /** BR-PEN-004 */
    static BigDecimal dailyRate(AccountType type) {
        return type == AccountType.BUSINESS
                ? new BigDecimal("0.000300")
                : new BigDecimal("0.000500");   // PERSONAL 與 OTHER
    }

    /** 回傳 Optional.empty() 代表不需更新（BR-PEN-001、002） */
    public Optional<PenaltyResult> calculate(LoanAccount acct, LocalDate businessDate) {
        if (acct.status() != AccountStatus.ACTIVE) return Optional.empty();

        // 隱性行為 6：無法解析的到期日在讀檔時轉成 null，不可拿來計算
        if (acct.dueDate() == null) {
            return Optional.of(PenaltyResult.invalidDueDate(acct.accountNo()));
        }

        long daysOverdue = ChronoUnit.DAYS.between(acct.dueDate(), businessDate);
        if (daysOverdue <= GRACE_DAYS) return Optional.empty();

        // BR-PEN-005：四捨五入（COBOL ROUNDED = HALF_UP）
        BigDecimal penalty = acct.principal()
                .multiply(dailyRate(acct.accountType()))
                .multiply(BigDecimal.valueOf(daysOverdue))
                .setScale(2, RoundingMode.HALF_UP);

        // BR-PEN-008：溢位。舊系統先檢查溢位、後套上限（隱性行為 10）；
        // 若業務決定修正，把這段移到套用上限之後
        if (penalty.compareTo(MAX_PENALTY) > 0) {
            return Optional.of(PenaltyResult.sizeError(acct.accountNo(), daysOverdue));
        }

        // BR-PEN-006：上限無條件捨去（COBOL 未加 ROUNDED = DOWN）
        BigDecimal cap = acct.principal().multiply(CAP_RATIO)
                .setScale(2, RoundingMode.DOWN);
        // 若要保留舊系統 Bug：cap = cap.remainder(new BigDecimal("10000000"));

        boolean capped = penalty.compareTo(cap) > 0;
        return Optional.of(PenaltyResult.ok(
                acct.accountNo(), daysOverdue, capped ? cap : penalty, capped));
    }
}
```

## 2.11 詞彙表

| 業務用語 | 英文／程式命名 | 原始 COBOL 名稱 |
|---|---|---|
| 帳號 | `accountNo` | `ACCT-NO` |
| 正常戶 | `AccountStatus.ACTIVE` | `ACCT-ACTIVE`（`'A'`） |
| 結清戶 | `AccountStatus.CLOSED` | `ACCT-CLOSED`（`'C'`） |
| 凍結戶 | `AccountStatus.FROZEN` | `ACCT-FROZEN`（`'F'`） |
| 個人貸款 | `AccountType.PERSONAL` | `ACCT-PERSONAL`（`'PL'`） |
| 企業貸款 | `AccountType.BUSINESS` | `ACCT-BUSINESS`（`'BL'`） |
| 本金 | `principal` | `ACCT-PRINCIPAL` |
| 到期日 | `dueDate` | `ACCT-DUE-DATE` |
| 逾期天數 | `daysOverdue` | `WS-DAYS-OVERDUE` |
| 免收違約金期間 | `GRACE_DAYS` | `WS-GRACE-DAYS` |
| 日利率 | `dailyRate` | `WS-DAILY-RATE` |
| 違約金 | `penaltyAmount` | `ACCT-PENALTY-AMT`／`WS-PENALTY` |
| 違約金上限 | `penaltyCap` | `WS-PENALTY-CAP` |
| 營業日 | `businessDate` | `WS-RUN-DATE`（實際是系統日期） |

## 2.12 待業務確認事項

| # | 問題 | 相關 | 建議 |
|---:|---|---|---|
| 1 | 帳戶類型不是 PL／BL 時，比照個人貸款計收是否正確？ | BR-PEN-004 | 確認後列為正式規則，或改成拒絕處理 |
| 2 | 上限用無條件捨去，是刻意設計嗎？ | 隱性行為 2 | 確認新系統要沿用還是統一四捨五入 |
| 3 | 本金 5,000 萬以上時上限被截斷（剛好 5,000 萬時違約金為 0），是否已造成少收違約金？ | 隱性行為 3 | 先查主檔，再決定是否修正 |
| 4 | 複利計算方案是否已確定不用？ | 隱性行為 7 | 確認後刪除 |
| 5 | 延遲或補跑時，應以哪一天為計算基準日？ | 隱性行為 1 | 新系統改用營業日參數 |
| 6 | 違約金溢位但應封頂的帳戶，是否應改為封頂？ | 隱性行為 10 | 先套上限再檢查溢位，並清查 SIZE ERROR 紀錄 |
| 7 | 本金是否可能為負？該如何處理？ | 隱性行為 11 | 建議不計違約金，列入例外 |
| 8 | 結清或不再逾期的帳戶，舊違約金由誰清除？ | 隱性行為 12 | 確認是否有其他程式處理，沒有就列為新規則 |

---

# 3. 案例二：ACCTINQ 放款帳戶查詢交易

示範原始碼：`src/ACCTINQ.cbl`（220 行）、`bms/ACIQSET.bms`、`copy/ACCTREC.cpy`（與 PENCALC 共用）。

## 3.1 系統概觀

ACCTINQ 讓分行櫃員在 3270 終端機輸入帳號，查詢放款帳戶的狀態、本金、違約金和應繳總額。交易代碼 `ACIQ`。用現代的說法，它是**唯讀的查詢 API 加上一個表單畫面**。

```mermaid
flowchart LR
    TELLER["分行櫃員<br/>3270 終端機"] -->|"交易代碼 ACIQ"| CICS["CICS 區域"]
    CICS --> PGM["ACCTINQ<br/>查詢程式"]
    PGM -->|"唯讀"| MASTER[("放款帳戶主檔<br/>ACCTMAST<br/>VSAM KSDS")]
    PGM -->|"失敗次數過多"| AUDT[("稽核佇列<br/>TD Queue AUDT")]
    BATCH["PENCALC<br/>每日違約金批次"] -->|"每晚更新違約金"| MASTER
```

畫面上的違約金是 PENCALC **最後一次成功計算的結果**，不是即時計算。通常是前一晚，實際日期以畫面上的 `AS OF` 為準。

## 3.2 CICS 概念對照表

| CICS／3270 | 這支程式裡的實例 | 現代對應 |
|---|---|---|
| Transaction ID | `ACIQ` | API 路由／Endpoint |
| Pseudo-conversational | 每次按鍵都重新啟動程式 | 無狀態的 HTTP Request |
| `COMMAREA` | `WS-COMMAREA`（20 bytes） | Server-side Session |
| `EIBCALEN = 0` | 第一次進入交易 | 沒有 Session，第一次載入頁面 |
| `EIBAID` | Enter／PF3／PF5 | 使用者按了哪個按鈕 |
| `RETURN TRANSID(...)` | 第 78–82 行 | 回應結束，並保留 Session |
| `RETURN`（不帶 TRANSID） | `9000-EXIT` | 登出／銷毀 Session |
| BMS Mapset／Map | `ACIQSET`／`ACIQMAP` | HTML 表單／View 範本 |
| Symbolic map | `ACIQMAPI`／`ACIQMAPO` | Request DTO／View Model |
| `SEND MAP ... ERASE` | `8000-SEND-MAP` | 整頁重新渲染 |
| `SEND MAP ... DATAONLY` | `8100-SEND-DATAONLY` | 只更新部分欄位 |
| `EXEC CICS READ` | `3000-READ-ACCOUNT` | `repository.findById()` |
| `RESP(NOTFND)` | 查無帳號 | HTTP 404 |
| `RESP(NOTOPEN／DISABLED)` | 批次執行中 | HTTP 503 |
| `EXEC CICS ABEND` | `AIQ1` | HTTP 500 |
| TD Queue | `AUDT` | 稽核 Log |
| `EIBTRMID` | 終端機代號 | Client ID／來源 IP |

## 3.3 畫面與 API 契約

```text
ACIQ                       LOAN ACCOUNT INQUIRY

ACCOUNT NO : 0000123456

STATUS     : ACTIVE
TYPE       : PERSONAL
PRINCIPAL  :     100,000.00
DUE DATE   : 2026-11-02
PENALTY    :       2,250.00   AS OF 2026-12-17

TOTAL DUE  :     102,250.00

(第 22 行：訊息區)

ENTER=INQUIRE  PF3=EXIT  PF5=REFRESH
```

```yaml
# 原 CICS TRANID: ACIQ, Program: ACCTINQ, Map: ACIQSET/ACIQMAP
GET /loan-accounts/{accountNo}

path:
  accountNo: string, pattern ^[0-9]{10}$   # 10 位數字，補零由前端處理（見 3.8 節第 1 項）

responses:
  200:
    accountNo: string
    status: enum [ACTIVE, CLOSED, FROZEN, UNKNOWN]
    accountType: string                     # PERSONAL / BUSINESS / 原始代碼
    dueDate: date
    amountsMasked: boolean                  # 凍結戶 = true
    principal: decimal(11,2) | null         # 凍結戶為 null
    penaltyAmount: decimal(9,2) | null      # 凍結戶為 null
    penaltyAsOf: date | null
    totalDue: decimal(11,2) | null          # 本金 + 違約金
    message: string
  400: 帳號格式錯誤
  404: 查無帳號
  429: 連續查無次數超過上限，Session 結束
  503: 批次執行中，暫停服務
  500: 未預期錯誤（ABEND AIQ1）
```

**銀行環境要注意**：帳號放在 URL 路徑會留在 access log、代理伺服器和瀏覽器紀錄裡。若資安規範不允許，改用 `POST` 把帳號放在 request body，或在 log 遮罩。

| 3270 按鍵 | 原始行為 | 現代對應 |
|---|---|---|
| Enter | 查詢輸入的帳號 | `GET /loan-accounts/{accountNo}` |
| PF5 | 重新查詢上一次成功查到的帳號；沒有時顯示「NO PREVIOUS INQUIRY TO REFRESH」 | 重新整理按鈕，沒有上一筆時停用 |
| PF3 | 結束交易 | 登出／關閉頁面 |
| 其他鍵（含 CLEAR、PA 鍵） | 顯示「INVALID KEY」，CLEAR 的問題見 3.8 節第 9 項 | 前端停用其他按鈕 |

## 3.4 互動流程

```mermaid
sequenceDiagram
    actor U as 櫃員
    participant T as 3270 終端機
    participant C as CICS
    participant P as ACCTINQ
    participant F as ACCTMAST
    U->>T: 輸入 ACIQ
    T->>C: 啟動交易 ACIQ
    C->>P: 執行（EIBCALEN = 0）
    P->>T: SEND MAP ERASE（空白畫面）
    P->>C: RETURN TRANSID ACIQ + COMMAREA
    Note over P: 程式結束，不佔用資源
    U->>T: 輸入帳號，按 Enter
    T->>C: 送出畫面資料
    C->>P: 重新執行（帶回 COMMAREA）
    P->>T: RECEIVE MAP
    P->>F: READ（以帳號為鍵）
    F-->>P: 帳戶記錄
    P->>T: SEND MAP ERASE（顯示結果）
    P->>C: RETURN TRANSID ACIQ + COMMAREA
```

**為什麼每按一次鍵程式就結束？** 這叫 pseudo-conversational：櫃員看畫面、打字時程式不在記憶體裡；按下按鍵後 CICS 才重新啟動程式，並把上次存的 `COMMAREA` 交回來。這跟「每個 Request 都是無狀態的，狀態放在 Session」是同一個概念。

```mermaid
stateDiagram-v2
    [*] --> 等待輸入: 第一次進入交易
    等待輸入 --> 顯示結果: Enter，查到帳號
    等待輸入 --> 等待輸入: Enter，格式錯誤或查無帳號（未達 3 次）<br/>或 PF5，沒有上一個帳號
    顯示結果 --> 顯示結果: Enter 查別的帳號／PF5 重新查詢
    顯示結果 --> 等待輸入: Enter，查無帳號
    等待輸入 --> 強制結束: 連續第 3 次查無帳號
    顯示結果 --> 強制結束: 連續第 3 次查無帳號
    強制結束 --> [*]: 寫稽核紀錄
    等待輸入 --> [*]: PF3
    顯示結果 --> [*]: PF3
```

## 3.5 程式結構

> 這一節用來追溯原始碼。只想了解業務行為，請看 3.4 節和 3.7 節。

```mermaid
flowchart TD
    M["0000-MAIN<br/>handleRequest()"] --> FT["1000-FIRST-TIME<br/>showEmptyForm()"]
    M --> INQ["2000-INQUIRE<br/>inquire()"]
    M --> RF["2500-REFRESH<br/>refresh()"]
    M --> EX["9000-EXIT<br/>logout()"]
    M --> SD["8100-SEND-DATAONLY<br/>showMessage()"]
    INQ --> RD["3000-READ-ACCOUNT<br/>loadAccount()"]
    INQ --> SD
    RF --> RD
    RF --> SD
    RD --> FMT["4000-FORMAT-SCREEN<br/>toViewModel()"]
    RD --> SM["8000-SEND-MAP<br/>render()"]
    RD --> SD
    RD --> FX["9100-FORCE-EXIT<br/>lockOut()"]
    FMT --> FD["4100-FORMAT-DATE<br/>formatDate()"]
    FT --> SM
```

| Paragraph | 行號 | 建議的現代命名 | 職責 |
|---|---:|---|---|
| `0000-MAIN` | 59–82 | `handleRequest()` | 還原 Session、依按鍵分派、保留 Session |
| `1000-FIRST-TIME` | 84–88 | `showEmptyForm()` | 初始化 Session，顯示空白畫面 |
| `2000-INQUIRE` | 90–105 | `inquire()` | 接收畫面、驗證帳號格式 |
| `2500-REFRESH` | 107–114 | `refresh()` | 用 Session 中的上一個帳號重新查詢 |
| `3000-READ-ACCOUNT` | 116–143 | `loadAccount()` | 讀主檔、依回應碼分流、計算失敗次數 |
| `4000-FORMAT-SCREEN` | 145–180 | `toViewModel()` | 狀態與類型轉文字、凍結戶遮罩、算應繳總額 |
| `4100-FORMAT-DATE` | 182–185 | `formatDate()` | `YYYYMMDD` 轉 `YYYY-MM-DD` |
| `8000-SEND-MAP` | 187–193 | `render()` | 整頁渲染 |
| `8100-SEND-DATAONLY` | 195–202 | `showMessage()` | 只更新訊息列 |
| `9000-EXIT` | 204–208 | `logout()` | 結束 Session |
| `9100-FORCE-EXIT` | 210–220 | `lockOut()` | 寫稽核紀錄、強制結束 Session |

## 3.6 資料模型

**Session 內容（`COMMAREA`，20 bytes）**

| 原始欄位 | 現代欄位名 | 型別 | Offset | 長度 | 說明 |
|---|---|---|---:|---:|---|
| `CA-LAST-ACCT-NO` | `lastAccountNo` | `string(10)` | 1 | 10 | 上一次成功查到的帳號，給 PF5 用 |
| `CA-NOTFND-CNT` | `consecutiveNotFound` | `int` | 11 | 1 | 連續查無次數，查到就歸零 |
| `FILLER` | — | — | 12 | 9 | 保留 |

**畫面欄位對照**

| 畫面欄位 | 長度 | 輸入／輸出 | 資料來源 | API 欄位 | 格式 |
|---|---:|---|---|---|---|
| `ACCTNO` | 10 | 輸入 + 輸出 | 使用者輸入 | `accountNo` | 只接受數字鍵 |
| `STATUS` | 8 | 輸出 | `ACCT-STATUS` | `status` | `ACTIVE`／`CLOSED`／`FROZEN`／`UNKNOWN` |
| `ACTYPE` | 8 | 輸出 | `ACCT-TYPE` | `accountType` | `PERSONAL`／`BUSINESS`／原始代碼 |
| `PRINC` | 15 | 輸出 | `ACCT-PRINCIPAL` | `principal` | `ZZZ,ZZZ,ZZ9.99-` |
| `DUEDT` | 10 | 輸出 | `ACCT-DUE-DATE` | `dueDate` | `YYYY-MM-DD` |
| `PENAMT` | 15 | 輸出 | `ACCT-PENALTY-AMT` | `penaltyAmount` | `ZZZ,ZZZ,ZZ9.99-` |
| `PENDT` | 10 | 輸出 | `ACCT-LAST-CALC-DATE` | `penaltyAsOf` | `YYYY-MM-DD` |
| `TOTDUE` | 15 | 輸出 | 本金 + 違約金 | `totalDue` | `ZZZ,ZZZ,ZZ9.99-` |
| `MSG` | 60 | 輸出 | 程式訊息 | `message` | 文字 |

## 3.7 業務規則目錄

以下規則的 When，除非另外註明，都是「櫃員按 Enter 查詢」。ACCTINQ 沒有執行過，所以沒有〔已執行〕的項目。

**BR-INQ-001 帳號必須是數字** 〔程式碼，補零行為待驗證〕
- Given 櫃員輸入含有非數字字元的帳號，例如 `12-456`
- Then 顯示「ACCOUNT NO MUST BE NUMERIC」，不查詢
- *輸入不滿 10 位時，BMS 預期會靠右補零，`123456` 會變成 `0000123456` 並正常查詢，見 3.8 節第 1 項*
- *來源：第 99–101 行；`ACIQSET.bms` 第 11 行*

**BR-INQ-002 查無帳號** 〔程式碼〕
- Given 帳號格式正確但不存在，且這次查詢後連續查無次數未達 3 次
- Then 顯示「ACCOUNT NOT FOUND」，連續查無次數 +1
- *來源：第 128–134 行*

**BR-INQ-003 連續 3 次查無帳號就強制結束** 〔程式碼〕
- Given 同一 Session 已連續 2 次查無
- When 第 3 次又查無
- Then 寫稽核紀錄（事件、終端機代號、帳號），結束 Session；中間查到一次，次數歸零
- *來源：第 124、130–131 行，`9100-FORCE-EXIT`*

**BR-INQ-004 凍結戶遮罩金額** 〔程式碼〕
- Given 帳戶狀態為 FROZEN
- Then 本金、違約金、應繳總額顯示為 `*`，訊息「ACCOUNT FROZEN - CONTACT BRANCH」；其他欄位照常顯示
- *來源：第 167–169 行（2016-02 稽核要求）*

**BR-INQ-005 應繳總額 = 本金 + 違約金** 〔程式碼〕
- Given 帳戶存在，且不是凍結戶
- Then 應繳總額 = 主檔的本金 + 主檔的違約金，不含上次計算後新增的逾期天數
- *來源：第 171–172 行*

**BR-INQ-006 違約金顯示最後一次計算的結果** 〔程式碼〕
- Given 帳戶存在，且不是凍結戶
- Then 違約金直接取自主檔，不重新計算，並以 `AS OF` 顯示最後計算日
- *來源：第 163–165 行（計算日）、第 175–176 行（違約金）*

**BR-INQ-007 批次執行期間暫停服務** 〔程式碼〕
- Given 主檔已關閉或停用
- Then 顯示「SYSTEM UNAVAILABLE - BATCH IN PROGRESS」
- *程式只知道檔案無法使用，不知道原因；其他原因關檔也會顯示同一則訊息*
- *來源：第 136–140 行*

**BR-INQ-008 無法辨識的狀態或類型** 〔程式碼〕
- Given 狀態不是 A／C／F，或類型不是 PL／BL
- Then 狀態顯示 `UNKNOWN`；類型直接顯示原始代碼
- *來源：第 148–158 行*

## 3.8 隱性行為與風險

1. **帳號補零靠的是 BMS 預設值，程式裡看不到**〔待驗證〕：`ACCTNO` 設了 `NUM` 但沒有寫 `JUSTIFY`。依 [IBM 的 DFHMDF 說明](https://www.ibm.com/docs/en/SSGMCP_5.3.0/com.ibm.cics.ts.applicationprogramming.doc/topics/dfhp473.html)，此時預設靠右並補零，所以輸入 `123456` 會變成 `0000123456`。只看 COBOL 會誤以為必須輸入滿 10 位。新系統的前端要自己補零，否則櫃員的操作習慣會失效。
2. **查無帳號時，畫面殘留上一個帳戶的資料（Bug）**〔程式碼〕：`8100-SEND-DATAONLY` 只更新訊息列。先查到 A，再輸入不存在的 B，畫面顯示 B 帳號、A 的金額、「ACCOUNT NOT FOUND」。新系統查無資料時應清空結果區。
3. **失敗次數限制很容易繞過（安全性弱點）**〔程式碼〕：次數存在 `COMMAREA`，PF3 結束後重新進入就歸零。新系統應以使用者或終端機為單位，存在伺服器端（如 Redis／DynamoDB 加 TTL），**不要**放在前端或 JWT。
4. **違約金不是即時資料**〔程式碼〕：通常是前一晚的結果；若該帳戶在批次發生 SIZE ERROR，會停在更早的日期。要改即時計算，需先確認櫃員收款以哪個金額為準。
5. **從沒計算過違約金的帳戶，日期顯示 `0000-00-00`**〔程式碼〕：API 應回傳 `null`。
6. **結清戶仍顯示應繳總額**〔程式碼〕：可能誤導，需業務確認。未清除的舊違約金也會算進去（見 2.7 節第 12 項）。
7. **應繳總額可能溢位**〔程式碼〕：`WS-TOTAL-DUE` 是 `S9(9)V99`，`COMPUTE` 沒有 `ON SIZE ERROR`。
8. **批次執行期間無法查詢**〔待驗證〕：PENCALC 以 `DISP=OLD` 獨占主檔，CICS 必須先關檔，每晚有服務中斷。改成資料庫後要決定批次中途查詢看到的版本。
9. **按 CLEAR 後只剩一行訊息**〔程式碼〕：CLEAR 會清空整個螢幕，但程式把它當成無效按鍵，只用 `DATAONLY` 送出訊息，欄位標題不會重新出現。新系統的 Web 畫面沒有這個問題。
10. **只有失敗才留稽核紀錄**〔程式碼〕：成功的查詢不寫 `AUDT`。新系統是否要記錄所有客戶資料查詢，需跟稽核單位確認。

## 3.9 錯誤處理對照

| 情境 | CICS 回應碼 | 畫面訊息 | 建議 HTTP | Session 影響 |
|---|---|---|---:|---|
| 查到帳號 | `NORMAL` | （空白，或凍結訊息） | 200 | 失敗次數歸零 |
| 沒輸入任何資料 | `MAPFAIL`，或正常接收（見表後說明） | PLEASE ENTER ACCOUNT NO，或 ACCOUNT NO MUST BE NUMERIC | 400 | 不變 |
| 帳號含非數字字元 | — | ACCOUNT NO MUST BE NUMERIC | 400 | 不變 |
| 查無帳號 | `NOTFND` | ACCOUNT NOT FOUND | 404 | 失敗次數 +1 |
| 連續第 3 次查無 | `NOTFND` | TOO MANY FAILED INQUIRIES - SESSION ENDED | 429 | 結束 |
| 批次執行中 | `NOTOPEN`／`DISABLED` | SYSTEM UNAVAILABLE - BATCH IN PROGRESS | 503 | 不變 |
| 其他錯誤 | 其他 | （交易異常結束 `AIQ1`） | 500 | 結束 |
| 按 PF5，但沒有上一個帳號 | — | NO PREVIOUS INQUIRY TO REFRESH | — | 不變 |
| 按了不支援的鍵 | — | INVALID KEY - USE ENTER, PF3 OR PF5 | — | 不變 |

**沒輸入資料時走哪個分支，要在主機上確認**〔待驗證〕：依 [IBM 說明](https://ibm.com/support/knowledgecenter/SSGMCP_5.3.0/com.ibm.cics.ts.applicationprogramming.doc/topics/dfhp31o.html)，按 Enter 時要所有欄位都沒有 MDT（已修改標記）才會發生 `MAPFAIL`。但 `ACCTNO` 設了 `FSET`，畫面一送出就帶 MDT，所以第一次進入畫面直接按 Enter，可能不會觸發 `MAPFAIL`，而是進到數字檢查。

## 3.10 測試案例（PENCALC 最後一次在 2026-12-17 執行）

預期結果由程式碼推得，**尚未執行**。「200」等代碼是對應的新系統結果。

| # | 對應規則 | 前置狀態 | 輸入 | 預期結果 |
|---:|---|---|---|---|
| 1 | BR-INQ-005、006 | 0000123456：ACTIVE、PL、本金 100,000.00、違約金 2,250.00 | Enter `0000123456` | 200，應繳總額 102,250.00，AS OF 2026-12-17 |
| 2 | BR-INQ-001 | — | Enter `12-456` | 400 |
| 3 | BR-INQ-002 | 帳號不存在 | Enter `9999999999` | 404，失敗次數 = 1 |
| 4 | BR-INQ-003 | 失敗次數已是 2 | Enter 不存在的帳號 | 429，Session 結束，稽核佇列有一筆紀錄 |
| 5 | BR-INQ-003 | 失敗次數已是 2 | Enter `0000123456` | 200，失敗次數歸零 |
| 6 | BR-INQ-004 | 0000777777：FROZEN | Enter `0000777777` | 200，金額全部遮罩 |
| 7 | BR-INQ-007 | 主檔已關閉 | Enter `0000123456` | 503 |
| 8 | BR-INQ-008 | 帳戶類型為 `XX` | Enter 該帳號 | 200，類型顯示 `XX` |
| 9 | 隱性行為 2 | 剛查過 0000123456 | Enter `9999999999` | 舊系統：結果區仍顯示舊資料；新系統：清空 |
| 10 | 隱性行為 3 | 失敗 2 次後按 PF3，再重新進入 | Enter 不存在的帳號 | 舊系統：失敗次數 = 1（被繞過）；新系統：應為 429 |
| 11 | 3.3 節 | 剛查過 0000123456 | PF5 | 200，重新顯示最新資料 |
| 12 | 3.9 節 | 剛進入交易，還沒查過 | PF5 | 顯示「NO PREVIOUS INQUIRY TO REFRESH」，失敗次數不變 |
| 13 | 隱性行為 9 | 剛查過 0000123456 | CLEAR | 舊系統：螢幕只剩「INVALID KEY」訊息；新系統：不適用 |
| 14 | 隱性行為 1 | 0000123456 存在 | Enter `123456` | 200，顯示 0000123456 的資料（待主機驗證） |

案例 9、10、13 是**預期差異**，做等價比對時要排除，並在驗收文件註明是刻意修正。

## 3.11 現代化參考實作（Spring Boot）

```java
@RestController
@Validated   // Spring Framework 6.1 以前需要，否則 @Pattern 不會生效
@RequestMapping("/loan-accounts")
public class LoanAccountInquiryController {

    private static final int MAX_CONSECUTIVE_NOT_FOUND = 3;   // BR-INQ-003

    private final LoanAccountRepository repository;
    private final InquiryAttemptStore attempts;   // 伺服器端計數，以使用者為單位；必須設 TTL，否則鎖定後無法解除
    private final AuditLog audit;

    public LoanAccountInquiryController(LoanAccountRepository repository,
                                        InquiryAttemptStore attempts, AuditLog audit) {
        this.repository = repository;
        this.attempts = attempts;
        this.audit = audit;
    }

    @GetMapping("/{accountNo}")
    public ResponseEntity<AccountView> inquire(
            @PathVariable @Pattern(regexp = "^[0-9]{10}$") String accountNo,   // BR-INQ-001
            @AuthenticationPrincipal User user) {

        if (attempts.count(user.id()) >= MAX_CONSECUTIVE_NOT_FOUND) {
            return ResponseEntity.status(HttpStatus.TOO_MANY_REQUESTS).build();
        }

        Optional<LoanAccount> found;
        try {
            found = repository.findById(accountNo);
        } catch (DataAccessResourceFailureException e) {             // BR-INQ-007
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).build();
        }

        if (found.isEmpty()) {                                        // BR-INQ-002
            int n = attempts.increment(user.id());
            if (n >= MAX_CONSECUTIVE_NOT_FOUND) {
                audit.write("NOTFND-LIMIT", user.id(), accountNo);
                return ResponseEntity.status(HttpStatus.TOO_MANY_REQUESTS).build();
            }
            return ResponseEntity.notFound().build();
        }

        attempts.reset(user.id());
        return ResponseEntity.ok(AccountView.from(found.get()));
    }
}

public record AccountView(
        String accountNo, String status, String accountType, LocalDate dueDate,
        boolean amountsMasked, BigDecimal principal, BigDecimal penaltyAmount,
        LocalDate penaltyAsOf, BigDecimal totalDue, String message) {

    static AccountView from(LoanAccount a) {
        LocalDate asOf = a.lastCalculatedDate();          // 未計算過為 null
        if (a.status() == AccountStatus.FROZEN) {         // BR-INQ-004
            return new AccountView(a.accountNo(), "FROZEN", a.accountTypeLabel(),
                    a.dueDate(), true, null, null, asOf, null,
                    "ACCOUNT FROZEN - CONTACT BRANCH");
        }
        BigDecimal total = a.principal().add(a.penaltyAmount());   // BR-INQ-005
        return new AccountView(a.accountNo(), a.statusLabel(), a.accountTypeLabel(),
                a.dueDate(), false, a.principal(), a.penaltyAmount(), asOf, total, "");
    }
}
```

實作時要補上：

- **格式錯誤的回應**：確認驗證失敗時回 400。使用 `@Validated` 時，`ConstraintViolationException` 要自行轉成 400。
- **鎖定時間**：舊系統重新進入交易就解除，新系統的 TTL 要由業務決定（見 3.12 節第 7 題）。

## 3.12 待業務確認事項

| # | 問題 | 相關 | 建議 |
|---:|---|---|---|
| 1 | 櫃員平常是否只輸入有效位數，靠系統補零？ | 隱性行為 1 | 先在主機確認補零行為，新系統由前端自動補零 |
| 2 | 查無帳號時畫面殘留舊資料，是否曾造成實際錯誤？ | 隱性行為 2 | 新系統直接修正 |
| 3 | 失敗次數限制應以 Session、使用者還是終端機為單位？ | 隱性行為 3 | 建議以使用者為單位，存在伺服器端 |
| 4 | 櫃員收款以畫面上的違約金為準，還是即時計算？ | 隱性行為 4 | 維持舊行為，或改即時計算並同步更新 PENCALC 規則 |
| 5 | 結清戶要不要顯示應繳總額？ | 隱性行為 6 | 建議不顯示，或顯示 0 |
| 6 | 新系統是否還需要每晚的服務中斷時間？ | 隱性行為 8 | 改資料庫後可取消，但要定義批次期間的資料一致性 |
| 7 | 連續查無 3 次後，要鎖定多久？由誰解除？ | 隱性行為 3 | 設定自動解除時間，並保留人工解除方式 |
| 8 | 成功的查詢是否也要留稽核紀錄？ | 隱性行為 10 | 建議記錄查詢者、帳號和時間 |
| 9 | 帳號可否出現在 URL 和 access log？ | 3.3 節 | 依資安規範決定改用 `POST` 或遮罩 |

---

# 4. 兩案例的交叉對照

| 項目 | PENCALC（批次） | ACCTINQ（線上） |
|---|---|---|
| 主檔存取 | 逐筆讀取 + 寫回（`DISP=OLD` 獨占） | 以帳號讀取一筆，唯讀 |
| 共用 Copybook | `ACCTREC` | `ACCTREC` |
| 違約金 | 計算並寫入 `ACCT-PENALTY-AMT` | 只讀取顯示 |
| 執行時間 | 每營業日 23:30 | 營業時間，批次期間暫停 |
| 錯誤回報 | 結束碼 + 報表 | 畫面訊息 + 稽核佇列 |
| 現代化後 | 排程批次（Step Functions／AWS Batch） | REST API + Web 前端 |

**拆微服務時要注意**：兩支程式共用同一份資料結構。違約金計算和帳戶查詢拆成兩個服務時，要先決定主檔由哪個服務擁有，另一個透過 API 或事件取得資料，不要兩個服務直接共用同一張表。

---

# 5. 附錄：示範原始碼

原始碼放在獨立檔案，文中的行號就是檔案裡的行號。這些檔案代表**被分析的舊系統**，文中指出的 Bug 都刻意保留。

| 檔案 | 類型 | 行數 | 說明 |
|---|---|---:|---|
| [`copy/ACCTREC.cpy`](copy/ACCTREC.cpy) | Copybook | 18 | 放款帳戶主檔，兩支程式共用 |
| [`src/PENCALC.cbl`](src/PENCALC.cbl) | COBOL 批次 | 180 | 每日逾期違約金 |
| [`jcl/PENCALCJ.jcl`](jcl/PENCALCJ.jcl) | JCL | 41 | 備份、計算、排序報表 |
| [`src/ACCTINQ.cbl`](src/ACCTINQ.cbl) | COBOL／CICS | 220 | 放款帳戶查詢 |
| [`bms/ACIQSET.bms`](bms/ACIQSET.bms) | BMS | 32 | 查詢畫面 |

用 GnuCOBOL 編譯 PENCALC（需要支援 indexed file 的版本）：

```bash
cobc -x -std=ibm -I copy src/PENCALC.cbl -o pencalc
```

ACCTINQ 需要 CICS 前置處理器，無法直接用 GnuCOBOL 編譯。

---

# 6. 授權條款

本專案的文件、圖檔與示範程式碼採用 [MIT License](LICENSE)。
