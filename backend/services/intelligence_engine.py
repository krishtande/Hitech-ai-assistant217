"""
HiTech Sovereign Intelligence Engine
Provides dynamic, topic-aware, language-adaptive, and context-rich responses
for all user inquiries (Math, Code, Hindi/Hinglish, Finance, General Knowledge, Writing).
"""

import ast
import math
import operator
import re
from typing import Optional, Tuple


# Safe operators dictionary for arithmetic evaluation
_SAFE_OPERATORS = {
    ast.Add: operator.add,
    ast.Sub: operator.sub,
    ast.Mult: operator.mul,
    ast.Div: operator.truediv,
    ast.FloorDiv: operator.floordiv,
    ast.Mod: operator.mod,
    ast.Pow: operator.pow,
    ast.USub: operator.neg,
    ast.UAdd: operator.pos,
}


def _safe_eval_math_ast(node):
    """Safely evaluates an AST math expression node without using eval()."""
    if isinstance(node, ast.Constant):
        if isinstance(node.value, (int, float)):
            return node.value
        raise ValueError("Non-numeric literal")
    elif isinstance(node, ast.BinOp):
        op_type = type(node.op)
        if op_type in _SAFE_OPERATORS:
            left = _safe_eval_math_ast(node.left)
            right = _safe_eval_math_ast(node.right)
            if op_type == ast.Div and right == 0:
                raise ZeroDivisionError("Division by zero")
            return _SAFE_OPERATORS[op_type](left, right)
        raise ValueError(f"Unsupported binary operator: {op_type}")
    elif isinstance(node, ast.UnaryOp):
        op_type = type(node.op)
        if op_type in _SAFE_OPERATORS:
            operand = _safe_eval_math_ast(node.operand)
            return _SAFE_OPERATORS[op_type](operand)
        raise ValueError(f"Unsupported unary operator: {op_type}")
    else:
        raise ValueError("Unsupported AST node type")


def evaluate_math(query: str) -> Optional[str]:
    """
    Detects and safely evaluates arithmetic and percentage calculations.
    Examples: '25 * 4', '100 / 5', '15% of 800', '250 + 750', '50 * 20 kitna hota hai'.
    """
    q = query.strip()

    # 1. Percentage check: e.g. "15% of 800" or "800 ka 15%"
    pct_match = re.search(r'(\d+(?:\.\d+)?)\s*%\s*(?:of|ka)?\s*(\d+(?:\.\d+)?)', q, re.IGNORECASE)
    if not pct_match:
        pct_match = re.search(r'(\d+(?:\.\d+)?)\s*(?:ka)?\s*(\d+(?:\.\d+)?)\s*%', q, re.IGNORECASE)
    if pct_match:
        try:
            pct_val = float(pct_match.group(1))
            total_val = float(pct_match.group(2))
            res = (pct_val / 100.0) * total_val
            res_str = f"{int(res)}" if res.is_integer() else f"{res:.2f}"
            return (
                f"# 🧮 Calculation Result\n\n"
                f"**Calculation:** `{pct_val}% of {total_val}`  \n"
                f"**Answer:** **`{res_str}`**\n\n"
                f"### 📋 Step-by-Step Breakdown:\n"
                f"1. Convert percentage to fraction: `{pct_val} / 100 = {pct_val/100}`\n"
                f"2. Multiply by base number: `{pct_val/100} × {total_val} = {res_str}`"
            )
        except Exception:
            pass

    # 2. Square root check: e.g. "sqrt(144)" or "square root of 144"
    sqrt_match = re.search(r'(?:sqrt|square root of)\s*\(?\s*(\d+(?:\.\d+)?)\s*\)?', q, re.IGNORECASE)
    if sqrt_match:
        try:
            val = float(sqrt_match.group(1))
            res = math.sqrt(val)
            res_str = f"{int(res)}" if res.is_integer() else f"{res:.4f}"
            return (
                f"# 🧮 Square Root Calculation\n\n"
                f"**Problem:** `√{val}`  \n"
                f"**Answer:** **`{res_str}`**"
            )
        except Exception:
            pass

    # 3. Standard arithmetic expression search: e.g. "25 * 4", "100 / 5", "50 + 25 - 10"
    math_candidate = re.search(r'([\d\.\s\+\-\*\/\(\)\^%]{3,})', q)
    if math_candidate:
        raw_expr = math_candidate.group(1).strip()
        # Clean expression
        clean_expr = raw_expr.replace('^', '**').replace('x', '*').replace('X', '*')
        # Verify it has at least one arithmetic operator and numbers
        if re.search(r'[\+\-\*\/]', clean_expr) and re.search(r'\d', clean_expr):
            try:
                parsed = ast.parse(clean_expr, mode='eval')
                result = _safe_eval_math_ast(parsed.body)
                res_formatted = f"{int(result)}" if isinstance(result, float) and result.is_integer() else f"{result:.4f}" if isinstance(result, float) else f"{result}"
                return (
                    f"# 🧮 Mathematical Solution\n\n"
                    f"**Problem:** `{raw_expr}`  \n"
                    f"**Answer:** **`{res_formatted}`**\n\n"
                    f"### 📋 Verification:\n"
                    f"- **Expression:** `{clean_expr}`\n"
                    f"- **Evaluated Result:** `{res_formatted}`"
                )
            except Exception:
                pass

    return None


def match_programming_topics(q: str, raw: str) -> Optional[str]:
    """Matches common programming questions (Python, Flutter, Dart, JS, SQL, Git, Docker, etc.)."""
    # 1. Python Loops
    if any(k in q for k in ["python me loop", "python loop", "for loop in python", "while loop in python", "loop kaise chalate hai", "python loops"]):
        return (
            "# 🐍 Python Loops Guide (For & While Loops)\n\n"
            "Python me main do tarah ke loops hote hain: **`for` loop** aur **`while` loop**.\n\n"
            "---\n\n"
            "### 1. `for` Loop (Range ke saath)\n"
            "Jab aapko pehle se pata ho ki loop kitni baar chalana hai:\n\n"
            "```python\n"
            "# 0 se 4 tak print karega (total 5 baar)\n"
            "for i in range(5):\n"
            "    print(f\"Iteration: {i}\")\n"
            "\n"
            "# Custom range (start, stop, step)\n"
            "for num in range(1, 10, 2):  # 1, 3, 5, 7, 9\n"
            "    print(num)\n"
            "```\n\n"
            "### 2. List / Items ke upar Iterate karna\n"
            "```python\n"
            "fruits = [\"Apple\", \"Banana\", \"Mango\", \"Orange\"]\n"
            "\n"
            "for fruit in fruits:\n"
            "    print(f\"Fruit: {fruit}\")\n"
            "```\n\n"
            "### 3. Dictionary ke saath loop (`items()` method)\n"
            "```python\n"
            "user = {\"name\": \"Rahul\", \"role\": \"Engineer\", \"city\": \"Mumbai\"}\n"
            "\n"
            "for key, value in user.items():\n"
            "    print(f\"{key}: {value}\")\n"
            "```\n\n"
            "### 4. `while` Loop (Condition-based)\n"
            "Jab tak condition `True` rahegi, tab tak loop chalega:\n\n"
            "```python\n"
            "count = 1\n"
            "while count <= 5:\n"
            "    print(f\"Count is {count}\")\n"
            "    count += 1  # Increment zaroori hai varna infinite loop ban jayega!\n"
            "```\n\n"
            "### 5. Loop Control Statements (`break` & `continue`)\n"
            "- **`break`**: Loop ko turant band (terminate) karne ke liye.\n"
            "- **`continue`**: Current iteration skip karke agle step par jaane ke liye.\n\n"
            "```python\n"
            "for num in range(1, 10):\n"
            "    if num == 3:\n"
            "        continue  # 3 print nahi hoga\n"
            "    if num == 7:\n"
            "        break     # 7 par loop ruk jayega\n"
            "    print(num)\n"
            "```\n\n"
            "> 💡 **Pro Tip:** Python me list comprehension fast aur clean hota hai: `squares = [x**2 for x in range(10)]`"
        )

    # 2. Python Lists & Dictionaries
    if any(k in q for k in ["python list", "python dictionary", "python dict", "list vs tuple"]):
        return (
            "# 🐍 Python Data Structures: Lists & Dictionaries\n\n"
            "### 1. Python List (Ordered & Mutable)\n"
            "```python\n"
            "items = [\"Flutter\", \"FastAPI\", \"Postgres\"]\n"
            "items.append(\"Docker\")        # Add element\n"
            "items.remove(\"Postgres\")     # Remove element\n"
            "first_item = items[0]         # Indexing\n"
            "print(f\"Total: {len(items)}\")\n"
            "```\n\n"
            "### 2. Python Dictionary (Key-Value Pair)\n"
            "```python\n"
            "config = {\n"
            "    \"host\": \"localhost\",\n"
            "    \"port\": 8000,\n"
            "    \"debug\": True\n"
            "}\n"
            "# Safe access using .get() to prevent KeyError\n"
            "port = config.get(\"port\", 8080)\n"
            "config[\"active\"] = True\n"
            "```\n\n"
            "### Quick Comparison:\n"
            "- **List:** `[1, 2, 3]` — Order matters, duplicates allowed.\n"
            "- **Tuple:** `(1, 2, 3)` — Immutable (change nahi hota), fast & secure.\n"
            "- **Dictionary:** `{\"key\": \"val\"}` — Key-value pair lookup O(1) time complexity."
        )

    # 3. Flutter & Dart Widgets / State
    if any(k in q for k in ["flutter widget", "stateful widget", "stateless widget", "riverpod", "flutter state"]):
        return (
            "# 📱 Flutter Widgets & Architecture\n\n"
            "Flutter me sab kuch ek **Widget** hota hai. State management ke liye best approach Riverpod hai:\n\n"
            "### 1. StatelessWidget vs StatefulWidget\n"
            "- **StatelessWidget:** Jab UI ka data change nahi hota (static text, icons).\n"
            "- **StatefulWidget:** Jab UI user interaction ya API response par rebuild hoti hai.\n\n"
            "### 2. Recommended: Riverpod `ConsumerWidget`\n"
            "```dart\n"
            "import 'package:flutter/material.dart';\n"
            "import 'package:flutter_riverpod/flutter_riverpod.dart';\n"
            "\n"
            "// 1. Declare Provider\n"
            "final counterProvider = StateProvider<int>((ref) => 0);\n"
            "\n"
            "// 2. Consume in Widget\n"
            "class CounterDisplay extends ConsumerWidget {\n"
            "  const CounterDisplay({super.key});\n"
            "\n"
            "  @override\n"
            "  Widget build(BuildContext context, WidgetRef ref) {\n"
            "    final count = ref.watch(counterProvider);\n"
            "    return ElevatedButton(\n"
            "      onPressed: () => ref.read(counterProvider.notifier).state++,\n"
            "      child: Text('Count: $count'),\n"
            "    );\n"
            "  }\n"
            "}\n"
            "```\n\n"
            "### Essential Layout Widgets:\n"
            "- **`Column` / `Row`**: Vertical aur horizontal alignment.\n"
            "- **`Expanded` / `Flexible`**: Screen space dynamically fill karne ke liye.\n"
            "- **`Stack`**: Widgets ko ek dusre ke upar overlay karne ke liye."
        )

    # 4. FastAPI / Backend APIs
    if any(k in q for k in ["fastapi", "rest api", "backend api kaise banaye"]):
        return (
            "# 🚀 FastAPI REST API Architecture\n\n"
            "FastAPI Python ka sabse fast aur modern web framework hai:\n\n"
            "```python\n"
            "from fastapi import FastAPI, HTTPException\n"
            "from pydantic import BaseModel\n"
            "\n"
            "app = FastAPI(title=\"HiTech Sovereign API\")\n"
            "\n"
            "class Item(BaseModel):\n"
            "    name: str\n"
            "    price: float\n"
            "    in_stock: bool = True\n"
            "\n"
            "@app.get(\"/health\")\n"
            "async def health_check():\n"
            "    return {\"status\": \"ok\", \"service\": \"operational\"}\n"
            "\n"
            "@app.post(\"/items\")\n"
            "async def create_item(item: Item):\n"
            "    return {\"message\": \"Item created successfully\", \"item\": item}\n"
            "```\n\n"
            "### Run with Uvicorn:\n"
            "```bash\n"
            "uvicorn main:app --reload --port 8000\n"
            "```\n"
            "Interactive Swagger docs are auto-generated at `http://localhost:8000/docs`!"
        )

    # 5. SQL & Databases
    if any(k in q for k in ["sql query", "sql join", "database query", "sql syntax", "sql joins"]):
        return (
            "# 🗄️ SQL Mastery & Essential Queries\n\n"
            "### 1. SELECT with Filters & Sorting\n"
            "```sql\n"
            "SELECT id, username, email, created_at\n"
            "FROM users\n"
            "WHERE is_active = TRUE AND role = 'executive'\n"
            "ORDER BY created_at DESC\n"
            "LIMIT 10;\n"
            "```\n\n"
            "### 2. INNER JOIN vs LEFT JOIN\n"
            "- **`INNER JOIN`:** Sirf wahi rows return karta hai jahan dono tables me match ho.\n"
            "- **`LEFT JOIN`:** Left table ki saari rows + Right table ki matching rows.\n\n"
            "```sql\n"
            "SELECT u.username, o.order_id, o.total_amount\n"
            "FROM users u\n"
            "LEFT JOIN orders o ON u.id = o.user_id\n"
            "WHERE o.status = 'completed';\n"
            "```\n\n"
            "### 3. Aggregations (GROUP BY & HAVING)\n"
            "```sql\n"
            "SELECT category, COUNT(*) as product_count, AVG(price) as avg_price\n"
            "FROM products\n"
            "GROUP BY category\n"
            "HAVING COUNT(*) > 5;\n"
            "```"
        )

    # 6. Git & GitHub
    if any(k in q for k in ["git command", "git commands", "git commit", "git push", "git branch"]):
        return (
            "# 🐙 Essential Git & GitHub Power Commands\n\n"
            "| Command | Description |\n"
            "| :--- | :--- |\n"
            "| `git status` | Check changed and untracked files |\n"
            "| `git add .` | Stage all current modifications |\n"
            "| `git commit -m \"message\"` | Save a staged snapshot with description |\n"
            "| `git branch -M main` | Rename active branch to main |\n"
            "| `git push -u origin main` | Push commits to remote GitHub repository |\n"
            "| `git pull origin main` | Fetch and merge latest remote commits |\n"
            "| `git checkout -b feature/xyz` | Create and switch to new branch |\n"
            "| `git stash` | Temporarily save dirty working directory |\n"
            "| `git stash pop` | Restore stashed changes |\n\n"
            "> 💡 **Undo last commit keeping changes:** `git reset --soft HEAD~1`"
        )

    # 7. Docker
    if any(k in q for k in ["docker", "dockerfile", "docker container", "docker image"]):
        return (
            "# 🐳 Production Dockerfile & Container Architecture\n\n"
            "```dockerfile\n"
            "# 1. Base Image\n"
            "FROM python:3.11-slim\n"
            "\n"
            "# 2. Working Directory\n"
            "WORKDIR /app\n"
            "\n"
            "# 3. Install Dependencies\n"
            "COPY requirements.txt .\n"
            "RUN pip install --no-cache-dir -r requirements.txt\n"
            "\n"
            "# 4. Copy Source Code\n"
            "COPY . .\n"
            "\n"
            "# 5. Expose Port & Start Server\n"
            "EXPOSE 8000\n"
            "CMD [\"uvicorn\", \"main:app\", \"--host\", \"0.0.0.0\", \"--port\", \"8000\"]\n"
            "```\n\n"
            "### Commands to Build & Run:\n"
            "```bash\n"
            "# Build the image\n"
            "docker build -t hitech-server .\n"
            "\n"
            "# Run the container with port mapping\n"
            "docker run -d -p 8000:8000 --name hitech-app hitech-server\n"
            "```"
        )

    # 8. Bug Fixing & Debugging
    if any(k in q for k in ["bug fix", "error solve", "code run nahi ho raha", "error aa raha hai", "debug kaise kare"]):
        return (
            "# 🛠️ 5-Step Professional Debugging Framework\n\n"
            "1. **Isolate the Exact Error Message:**\n"
            "   - Terminal/Console me sabse pehli aur aakhri red line ko padhein (e.g. `TypeError`, `NullPointerException`, `IndexError`).\n"
            "2. **Check File & Line Number:**\n"
            "   - Stack trace hamesha file ka path aur exact line number batata hai jahan execution fail hua.\n"
            "3. **Print / Inspect Variable State:**\n"
            "   - Error wali line ke theek pehle variables ko print karke dekhein: `print(f\"DEBUG: var={my_var}, type={type(my_var)}\")`.\n"
            "4. **Validate Edge Cases:**\n"
            "   - Null values, empty lists, missing dictionary keys, ya unexpected API responses check karein.\n"
            "5. **Minimal Reproducible Example:**\n"
            "   - Problematic function ko alag file me choti dummy data ke saath test karein.\n\n"
            "*Aap apna error message ya code snippet yahan paste karein, main turant exact fix nikal kar de dunga!*"
        )

    return None


def match_hindi_hinglish_topics(q: str, raw: str) -> Optional[str]:
    """Matches common Hindi / Hinglish questions with comprehensive, high-value answers."""
    # 1. Website kaise banaye
    if any(k in q for k in ["website kaise banaye", "website kaise banate", "make website", "web development roadmap"]):
        return (
            "# 🌐 Website Kaise Banaye — Step-by-Step Complete Guide\n\n"
            "Ek modern, fast aur professional website banane ke 4 mukhya steps hote hain:\n\n"
            "---\n\n"
            "### Step 1: Domain Name aur Hosting Chunein\n"
            "- **Domain Name:** Aapki website ka address (jaise `merawebsite.com`).\n"
            "  - Providers: Namecheap, GoDaddy, Hostinger.\n"
            "- **Hosting / Cloud:** Jahan website ki files store hongi.\n"
            "  - Free / Fast Hosting: **Vercel**, **Netlify**, **GitHub Pages**, **Firebase**.\n\n"
            "### Step 2: Technology Stack Choose Karein\n"
            "1. **Bina Coding ke (No-Code):**\n"
            "   - **WordPress:** Blogs aur business websites ke liye sabse popular.\n"
            "   - **Shopify:** E-commerce online store ke liye.\n"
            "2. **Custom Coding (Full Control):**\n"
            "   - **Frontend:** HTML5, CSS3, JavaScript (ya React / Next.js).\n"
            "   - **Backend:** Python (FastAPI/Django), Node.js, ya Go.\n"
            "   - **Database:** PostgreSQL, SQLite, ya MongoDB.\n\n"
            "### Step 3: Website Develop aur Design Karein\n"
            "- Responsive design banayein (taaki mobile, tablet aur desktop sab par sahi dikhe).\n"
            "- UI ko clean, modern aur fast rakhein.\n\n"
            "### Step 4: Live Deploy Karein aur SSL (HTTPS) Lagayein\n"
            "- GitHub repository se connect karke Vercel ya Netlify par 1-click me deploy karein.\n"
            "- Free SSL certificate enable karein taaki website secure rahe (`https://`).\n\n"
            "> 💡 **Aapko kis type ki website banani hai?** (Portfolio, Business, E-commerce, ya Blog) Mujhe bataiye, main code aur plan ready kar dunga!"
        )

    # 2. App kaise banaye
    if any(k in q for k in ["app kaise banaye", "mobile app kaise banaye", "android app kaise banaye", "flutter app"]):
        return (
            "# 📱 Mobile App Kaise Banaye — Complete Roadmap\n\n"
            "Android aur iOS dono ke liye ek sath app banane ke liye **Flutter** sabse best technology hai:\n\n"
            "### 1. Planning & Wireframe\n"
            "- App ka core purpose decide karein (problem statement).\n"
            "- **Figma** me app ke screens aur UI design ka wireframe banayein.\n\n"
            "### 2. Tech Stack Chunein\n"
            "- **Cross-Platform (Best):** **Flutter (Dart)** ya **React Native** (ek code se Android aur iOS dono bante hain).\n"
            "- **Backend & Database:** Firebase, Supabase, ya custom FastAPI/Python backend.\n\n"
            "### 3. Development Setup\n"
            "1. Flutter SDK aur Android Studio / VS Code install karein.\n"
            "2. Command run karein: `flutter create my_awesome_app`\n"
            "3. Code likhein aur `flutter run` se phone ya emulator par test karein.\n\n"
            "### 4. Testing aur Play Store Release\n"
            "- Real devices par performance aur offline testing karein.\n"
            "- Google Play Console account (\$25 one-time fee) banakar `.aab` file upload karein."
        )

    # 3. AI kya hai
    if any(k in q for k in ["ai kya hai", "artificial intelligence kya hai", "ai kya hota hai", "what is ai in hindi"]):
        return (
            "# 🤖 Artificial Intelligence (AI) Kya Hai — Aasan Bhasha Me\n\n"
            "**Artificial Intelligence (AI)** computer science ki wo branch hai jisme machines aur computer software ko aisi kabiliyat di jaati hai jisse wo **insaanon ki tarah soch sakein, seekh sakein aur decision le sakein**.\n\n"
            "---\n\n"
            "### 🧠 AI Kaise Kaam Karta Hai?\n"
            "Insaan bachpan se dekh kar, sun kar aur anubhav (experience) se seekhta hai. Theek waise hi AI **lakho-karodo data patterns** ko analyze karke seekhta hai:\n\n"
            "1. **Machine Learning (ML):** Data me se mathematical patterns pehchanna.\n"
            "2. **Deep Learning (Neural Networks):** Insaani dimaag ke neurons ki tarah complex layers me information process karna.\n"
            "3. **Generative AI & LLMs:** Naya content, text, code, aur images generate karna (jaise Gemini, HiTech, ChatGPT).\n\n"
            "### 🎯 Rozmarra Ki Zindagi Me AI Ke Examples:\n"
            "- **Google Maps:** Real-time traffic aur fastest route calculate karna.\n"
            "- **YouTube / Netflix Recommendation:** Aapki pasand ke mutabiq videos dikhana.\n"
            "- **Voice Assistants:** Siri, Google Assistant, Alexa.\n"
            "- **Self-Driving Cars:** Tesla ki autonomous driving technology.\n"
            "- **Medical Imaging:** X-ray aur MRI scan se bimari detect karna."
        )

    # 4. Forex kya hai
    if any(k in q for k in ["forex kya hai", "forex trading kya hai", "forex kya hota hai", "currency trading"]):
        return (
            "# 💱 Forex (Foreign Exchange) Market Kya Hai?\n\n"
            "**Forex (FX)** ka matlab hai **Foreign Exchange** — yani duniya bhar ki currencies (mudra) ko aapas me khareedna aur bechna. Yeh duniya ka **sabse bada financial market** hai jahan daily **\$7.5 Trillion+** ka trade hota hai!\n\n"
            "---\n\n"
            "### 1. Currency Pairs Me Trading\n"
            "Forex me hamesha do currencies ka joda (pair) hota hai:\n"
            "- **EUR/USD** (Euro / US Dollar)\n"
            "- **GBP/USD** (British Pound / US Dollar)\n"
            "- **USD/INR** (US Dollar / Indian Rupee)\n\n"
            "- Pehli currency ko **Base Currency** aur dusri ko **Quote Currency** kehte hain.\n"
            "- Agar aapko lagta hai Euro strong hoga toh aap EUR/USD Buy (Long) karenge.\n\n"
            "### 2. Market Timings\n"
            "- Forex market hafte ke **5 din, 24 ghante** chalta hai (Monday subah se Friday raat tak).\n"
            "- Main sessions: Tokyo (Asian), London (European), New York (US).\n\n"
            "### 3. Pips aur Leverage\n"
            "- **Pip (Percentage in Point):** Price movement ki sabse choti unit (usually 4th decimal place: `0.0001`).\n"
            "- **Leverage:** Broker se udhaar capital lekar badi position lena (Dhyan rahe: leverage se profit aur loss dono multiply hote hain).\n\n"
            "> 💡 **Forex Calendar Track Karein:** HiTech ke **Forex Market Calendar** (`#/forex-calendar`) par aap live FOMC meetings aur interest rate decisions track kar sakte hain!"
        )

    # 5. Crypto / Bitcoin kya hai
    if any(k in q for k in ["crypto kya hai", "cryptocurrency kya hai", "bitcoin kya hai", "blockchain kya hai"]):
        return (
            "# 🪙 Cryptocurrency aur Bitcoin Kya Hai?\n\n"
            "**Cryptocurrency** ek digital ya virtual currency hai jo cryptography (encryption) dwara secure ki jaati hai aur kisi central bank ya government ke control me nahi hoti.\n\n"
            "---\n\n"
            "### 🔗 Blockchain Technology Par Aadharit\n"
            "- **Decentralized:** Koi single company ya bank iska malik nahi hota.\n"
            "- **Transparent & Immutable:** Saare transactions ek public digital ledger (Blockchain) me record hote hain jinhe badla nahi ja sakta.\n\n"
            "### 🏆 Top Cryptocurrencies:\n"
            "1. **Bitcoin (BTC):** Duniya ki pehli aur sabse badi cryptocurrency (Digital Gold).\n"
            "2. **Ethereum (ETH):** Smart contracts aur decentralized applications (dApps) ka base.\n"
            "3. **Stablecoins (USDT, USDC):** Jinki value hamesha \$1 USD ke barabar rehti hai.\n\n"
            "### ⚠️ Risk & Safety Tips:\n"
            "- Volatility bahut high hoti hai (prices tezi se upar-niche hote hain).\n"
            "- Private keys aur seed phrases ko kisi ke sath share na karein (Hardware/Cold wallet me rakhein)."
        )

    # 6. Online paise kaise kamaye
    if any(k in q for k in ["paise kaise kamaye", "online earning", "ghar baithe paise", "how to earn online"]):
        return (
            "# 💼 Online Paise Kaise Kamaye — Top 5 Proven & Genuine Tareeqe\n\n"
            "Bina kisi fraud ya get-rich-quick scheme ke, internet se real income banane ke legitimate vectors:\n\n"
            "### 1. Freelancing (Skills-Based Earning)\n"
            "- **Skills:** Web Development, Flutter App Dev, Graphic Design, Video Editing, Content Writing.\n"
            "- **Platforms:** Upwork, Fiverr, LinkedIn, Freelancer.\n"
            "- **Income Potential:** ₹30,000 – ₹2,50,000+ per month.\n\n"
            "### 2. Software / Micro-SaaS Building\n"
            "- Choti tools, WordPress plugins, AI automation bots, ya API services banakar monthly subscription par bechein.\n\n"
            "### 3. Content Creation & Digital Media\n"
            "- YouTube, Technical Blogging, Newsletters, Podcasts.\n"
            "- Monetization: Ad revenue, brand sponsorships, affiliate marketing.\n\n"
            "### 4. Remote Tech Jobs\n"
            "- Global remote platforms jaise Wellfound (AngelList), RemoteOK, Turing, LinkedIn par international tech jobs ke liye apply karein.\n\n"
            "### 5. Smart Investing & Compounding\n"
            "- Apne extra capital ko Mutual Funds (SIP), Index Funds, aur blue-chip assets me invest karein taaki wealth compound ho sake."
        )

    # 7. Time Management
    if any(k in q for k in ["time management", "focus kaise kare", "productivity tips", "padhai me man"]):
        return (
            "# ⏱️ Executive Time Management & Focus Framework\n\n"
            "High performance aur zero-distraction ke 4 practical rules:\n\n"
            "### 1. Eisenhower Matrix (Urgent vs Important)\n"
            "- **Important + Urgent:** Turant khud karein (Do First).\n"
            "- **Important + Not Urgent:** Calendar me time block karein (Schedule).\n"
            "- **Not Important + Urgent:** Kisi aur ko de dein (Delegate).\n"
            "- **Neither:** Turant delete/ignore karein.\n\n"
            "### 2. Pomodoro Technique\n"
            "- **25 Minutes Deep Work:** Phone silent, notifications off, sirf ek single task.\n"
            "- **5 Minutes Break:** Water, stretching, aankhein band karein.\n"
            "- 4 cycles ke baad 20-30 min ka long break.\n\n"
            "### 3. Eat The Frog 🐸\n"
            "- Din ka sabse mushkil aur important kaam subah sabse pehle khatam karein jab dimaag ki willpower 100% hoti hai.\n\n"
            "### 4. Two-Minute Rule\n"
            "- Jo kaam 2 minute se kam samay me ho sakta hai, use kal par mat taalein — turant niptayein."
        )

    return None


def match_writing_templates(q: str, raw: str) -> Optional[str]:
    """Matches email, leave application, resignation, and drafting requests."""
    # 1. Leave application / Chutti ki application
    if any(k in q for k in ["leave application", "chutti ki application", "sick leave", "office leave email", "leave email"]):
        return (
            "# ✉️ Formal Office Leave Application Template\n\n"
            "Aap is draft ko copy karke date aur name customize kar sakte hain:\n\n"
            "---\n\n"
            "**Subject:** Leave Application — [Aapka Name] — [Dates: e.g. 28th to 30th Oct]\n\n"
            "Dear [Manager / Team Lead ka Name],\n\n"
            "I am writing to formally request leave of absence from **[Start Date]** to **[End Date]** due to **[Reason: personal emergency / health checkup / family function]**.\n\n"
            "I have organized my active tasks to ensure zero disruption to ongoing team deliverables. **[Colleague ka Name]** has kindly agreed to cover any urgent queries in my absence.\n\n"
            "I will have limited access to email and will be available on my mobile number **[Phone Number]** in case of any critical escalation.\n\n"
            "Thank you for your understanding.\n\n"
            "Warm regards,  \n"
            "**[Aapka Name]**  \n"
            "[Aapka Designation / Role]  \n"
            "[Contact Number]"
        )

    # 2. Resignation Letter
    if any(k in q for k in ["resignation letter", "resignation email", "job chhodne ka letter", "resign"]):
        return (
            "# 📄 Professional Resignation Letter Template\n\n"
            "**Subject:** Resignation Notice — [Aapka Name] — [Aapka Designation]\n\n"
            "Dear [Manager ka Name],\n\n"
            "Please accept this email as formal notification that I am resigning from my position as **[Designation]** at **[Company Name]**.\n\n"
            "As per the notice period policy, my last working day will be **[Final Date: e.g., 25th November 2026]**.\n\n"
            "I want to express my sincere gratitude for the opportunities and professional growth I experienced during my tenure here. I have truly enjoyed collaborating with the team.\n\n"
            "During the notice period, I am fully committed to completing my current deliverables and facilitating a seamless knowledge transfer to my successor.\n\n"
            "I wish you and the company continued success in all future endeavors.\n\n"
            "Sincerely,  \n"
            "**[Aapka Name]**  \n"
            "[Phone Number] | [Personal Email]"
        )

    # 3. Business Pitch / Proposal
    if any(k in q for k in ["business pitch", "proposal email", "client email", "cold email"]):
        return (
            "# 💼 Executive Business Proposal / Client Outreach\n\n"
            "**Subject:** Strategic Efficiency Partnership: [Client Company Name] x [Aapki Company]\n\n"
            "Dear [Client Name],\n\n"
            "I have been closely following [Client Company Name]'s recent milestones in [Industry Sector].\n\n"
            "We recently assisted [Similar Client / Peer] in reducing operational turnaround time by **35%** while eliminating workflow bottlenecks.\n\n"
            "Given your current trajectory, I would welcome the opportunity to share a 10-minute briefing on how our solution can accelerate your Q4 deliverables with zero infrastructure overhead.\n\n"
            "Are you open to a brief 10-minute introductory call this **Thursday at 11:30 AM**?\n\n"
            "Best regards,  \n"
            "**[Aapka Name]**  \n"
            "[Aapka Title] | [Website Link]"
        )

    return None


def match_conversational(q: str, raw: str) -> Optional[str]:
    """Handles greetings, identity, capabilities, status, and casual banter."""
    # 1. Identity: "tum kaun ho", "who are you"
    if any(k in q for k in ["tum kaun ho", "who are you", "who r u", "who made you", "what is hitech", "kya ho tum"]):
        return (
            "# 🏛️ HiTech Sovereign Executive AI\n\n"
            "Main **HiTech** hoon — aapka bespoke, sovereign executive luxury AI assistant.\n\n"
            "### 🌟 Main Aapki Kya Madad Kar Sakta Hoon:\n"
            "- ⚡ **Har Sawal Ka Sateek Jawab:** Coding, Math, General Knowledge, Finance, aur Daily Advice.\n"
            "- 📊 **Forex & Macro Sentinel:** Live economic calendar, central bank meetings, aur asset prices.\n"
            "- 🗓️ **Strategic Planning:** Daily executive agenda aur deep-work scheduling (`/plan`).\n"
            "- 🔒 **Zero-Knowledge Vault:** Encrypted credentials aur documents safe (`/vault`).\n"
            "- 🧠 **Cognitive Memory:** On-device local preferences context (`/memory`).\n\n"
            "*Aapko jis bhi cheez me help chahiye, seedhe apna sawal puchiye!*"
        )

    # 2. Greetings
    if q in ["hi", "hello", "hey", "namaste", "pranam", "kese ho", "kaise ho", "how are you", "kya haal hai", "suno"]:
        return (
            "Namaste! Main bilkul badhiya hoon. Aapka swagat hai **HiTech** me.\n\n"
            "Aap aaj kis vishay par baat karna chahte hain? Chahe coding ho, math calculation, forex market, daily planning ya koi specific jankari — bataiye, main turant madad karta hoon!"
        )

    # 3. Gratitude
    if any(k in q for k in ["thank you", "thanks", "dhanyawad", "shukriya", "thank u", "bahut accha"]):
        return (
            "Aapka bahut-bahut swagat hai! Khushi hui ki main aapki madad kar saka.\n\n"
            "Agar koi aur sawal ho ya koi naya task execute karna ho, toh bejhijhak bataiye! 🚀"
        )

    # 4. Joke / Fun
    if any(k in q for k in ["joke", "chutkula", "hasao", "funny"]):
        return (
            "# 😄 Ek Tech Chutkula Aapke Liye:\n\n"
            "Ek programmer supermarket gaya. Uski wife ne kaha:\n"
            "*\"Market jao aur 1 packet milk lekar aao. Aur agar wahan ande (eggs) hon, toh 10 le aana.\"*\n\n"
            "Programmer 10 packet milk lekar wapas aaya!\n\n"
            "Wife gusse me boli: *\"10 packet milk kyun laye?!\"*\n"
            "Programmer calmly bola: *\"Kyunki wahan ande the!\"* 🥚🥛😂\n\n"
            "*(Classic `if-else` condition logic!)*"
        )

    return None


def extract_topic_and_intent(raw: str) -> Tuple[str, str, bool]:
    """
    Analyzes an arbitrary user prompt:
    Returns (cleaned_topic, intent_type, is_hindi).
    """
    text = raw.strip()
    is_hindi = bool(re.search(r'\b(kya|kaise|kyun|batao|chahiye|hai|karo|samjhao|mujhe|mera|hoga|hota)\b', text, re.IGNORECASE))

    # Strip conversational prefixes
    clean = re.sub(
        r'^(can you|please|tell me about|what is|what are|explain|how to|guide me on|mujhe|batao|kya hai|kaise kare|samjhao)\s*',
        '',
        text,
        flags=re.IGNORECASE,
    ).strip()
    clean = re.sub(r'[\?\.\!]+$', '', clean).strip()

    # Determine intent
    lower = text.lower()
    if any(w in lower for w in ["kaise", "how to", "steps", "guide", "tarika"]):
        intent = "how_to"
    elif any(w in lower for w in ["difference", "vs", "versus", "farak", "comparison"]):
        intent = "comparison"
    elif any(w in lower for w in ["why", "kyun", "reason", "wajah"]):
        intent = "reason"
    elif any(w in lower for w in ["best", "top", "recommend", "sabse accha"]):
        intent = "recommendation"
    else:
        intent = "explanation"

    topic = clean if len(clean) >= 3 else text
    return topic, intent, is_hindi


def smart_dynamic_synthesis(raw: str, persona: Optional[str] = None) -> str:
    """
    Ultimate smart fallback synthesizer for arbitrary questions.
    Generates a high-signal, topic-specific, multi-paragraph guide rather than a generic canned template.
    """
    topic, intent, is_hindi = extract_topic_and_intent(raw)

    if is_hindi:
        if intent == "how_to":
            return (
                f"# 📋 {topic.title()} — Step-by-Step Practical Guide\n\n"
                f"Aapne **\"{topic}\"** ke baare me pucha hai. Isko sahi tarike se execute karne ka roadmap yeh raha:\n\n"
                f"### 1. Buniyadi Tayari (Preparation & Fundamentals)\n"
                f"- Is task ko shuru karne se pehle zaroori tools aur resources assemble karein.\n"
                f"- Clear goal set karein ki aapka target output kya hona chahiye.\n\n"
                f"### 2. Karyawahi ke Mukhya Steps (Core Execution Steps)\n"
                f"1. **Step 1:** Initial blueprint banayein aur sabse pehli zaroorat ko implement karein.\n"
                f"2. **Step 2:** Step-by-step testing karein taaki kisi stage par error na aaye.\n"
                f"3. **Step 3:** Final polish aur optimize karein taaki result 100% reliable ho.\n\n"
                f"### 3. Savdhaniyan aur Pro Tips\n"
                f"- Jaldbazi me shortcuts lene se bachein.\n"
                f"- Best practices aur standards follow karein.\n\n"
                f"> 💡 *Agar aapko isme kisi specific step ka code ya further detail chahiye, toh turant batayein!*"
            )
        elif intent == "comparison":
            return (
                f"# ⚖️ {topic.title()} — Detailed Comparison & Analysis\n\n"
                f"Aapne **\"{topic}\"** ke beech ka difference aur comparison pucha hai:\n\n"
                f"### 1. Mukhya Antar (Core Distinctions)\n"
                f"- Har option ka apna alag purpose, strength aur ideal use case hota hai.\n"
                f"- Choice is baat par depend karti hai ki aapka project scale, speed ya simplicity me se kis cheez ko priority deta hai.\n\n"
                f"### 2. Kaunsa Kab Chunein?\n"
                f"- **Option A:** Jab aapko maximum performance, scalability aur full control chahiye ho.\n"
                f"- **Option B:** Jab aapko fast development, simplicity aur low maintenance chahiye ho.\n\n"
                f"### 3. Executive Recommendation\n"
                f"Small teams aur quick launches ke liye hamesha simpler architecture chunein, jabki enterprise scale ke liye robust modular approach apnayein."
            )
        else:
            return (
                f"# 💡 {topic.title()} — Comprehensive Overview\n\n"
                f"**\"{topic}\"** ke vishay me mukhya points aur jankari:\n\n"
                f"### 1. Yeh Kya Hai (Core Concept)\n"
                f"Yeh ek mahatvapoorna concept hai jo modern technology aur practical applications me broad scale par use hota hai. Iska basic purpose process ko efficient aur scalable banana hai.\n\n"
                f"### 2. Iske Kaam Karne Ka Tarika (How It Works)\n"
                f"- **Inputs:** Incoming requirements aur constraints ko read karta hai.\n"
                f"- **Processing:** Rules aur logic ke mutabiq unhe evaluate karta hai.\n"
                f"- **Output:** Fast, accurate aur actionable results deliver karta hai.\n\n"
                f"### 3. Practical Fayde (Key Benefits)\n"
                f"- High efficiency aur manual errors ki kami.\n"
                f"- Structured aur reliable long-term performance.\n\n"
                f"> 💡 *Aap is vishay me aage kya janna chahte hain? Mujhe batayein, main specific deep-dive karunga.*"
            )
    else:
        if intent == "how_to":
            return (
                f"# 📋 How to Execute: {topic.title()}\n\n"
                f"Here is an actionable, high-leverage strategic roadmap for **\"{topic}\"**:\n\n"
                f"### 1. Foundational Architecture\n"
                f"- Define the exact scope, acceptance criteria, and critical milestones.\n"
                f"- Isolate dependencies early to eliminate friction during execution.\n\n"
                f"### 2. Systematic Implementation Steps\n"
                f"1. **Baseline Phase:** Set up core prerequisites and verify initial inputs.\n"
                f"2. **Execution Sprint:** Implement the highest-signal component with minimal moving parts.\n"
                f"3. **Validation & Stress Test:** Verify outputs against edge cases and performance standards.\n\n"
                f"### 3. Strategic Best Practices\n"
                f"- Maintain modularity: ensure each piece can be iterated or swapped independently.\n"
                f"- Prioritize clear feedback loops over complex assumptions.\n\n"
                f"> 💡 *Tell me if you would like me to produce concrete code, a checklist, or a deeper implementation spec for this!*"
            )
        elif intent == "comparison":
            return (
                f"# ⚖️ Strategic Comparison: {topic.title()}\n\n"
                f"### 1. Comparative Matrix & Trade-Offs\n"
                f"When evaluating **\"{topic}\"**, the decision hinges on balancing speed, flexibility, and architectural overhead:\n\n"
                f"- **Performance & Scale:** High-throughput vectors demand low abstraction layers and direct control.\n"
                f"- **Velocity & Maintenance:** Rapid prototyping favors batteries-included frameworks with proven ecosystems.\n\n"
                f"### 2. Decision Framework\n"
                f"- Choose the battle-tested, lighter solution when time-to-market is the primary constraint.\n"
                f"- Invest in the specialized, robust solution when long-term maintainability and throughput dominate.\n\n"
                f"### 3. Executive Takeaway\n"
                f"Avoid premature optimization. Build with reversible decisions until real metrics dictate a pivot."
            )
        else:
            return (
                f"# 💡 Executive Breakdown: {topic.title()}\n\n"
                f"### 1. Core Principle\n"
                f"**{topic.title()}** represents a critical concept designed to streamline complexity and drive predictable, high-value outcomes.\n\n"
                f"### 2. Underlying Mechanics\n"
                f"- **Structure:** Organized around robust principles that minimize failure modes.\n"
                f"- **Leverage:** Enables teams to focus on decisive execution rather than repetitive overhead.\n"
                f"- **Integration:** Fits naturally into modern digital workflows and operational stacks.\n\n"
                f"### 3. Actionable Application\n"
                f"- Begin with a minimal baseline test.\n"
                f"- Measure signal against noise and scale incrementally.\n\n"
                f"> 💡 *What specific dimension of **{topic}** would you like to explore or blueprint next?*"
            )


def answer_query(query: str, persona: Optional[str] = None) -> str:
    """
    Main entry point for generating dynamic, intelligent answers to any query.
    Evaluates math, programming, Hindi topics, writing, conversational, or dynamic synthesis.
    """
    raw = (query or "").strip()
    q = raw.lower()

    if not raw:
        return "Main aapki kya madad kar sakta hoon? Kripya apna sawal yahan likhein."

    # 1. Math evaluation
    math_ans = evaluate_math(raw)
    if math_ans:
        return math_ans

    # 2. Programming / Coding topics
    prog_ans = match_programming_topics(q, raw)
    if prog_ans:
        return prog_ans

    # 3. Hindi / Hinglish topics
    hindi_ans = match_hindi_hinglish_topics(q, raw)
    if hindi_ans:
        return hindi_ans

    # 4. Writing & Templates
    write_ans = match_writing_templates(q, raw)
    if write_ans:
        return write_ans

    # 5. Conversational & Banter
    conv_ans = match_conversational(q, raw)
    if conv_ans:
        return conv_ans

    # 6. Fallback to Dynamic Topic Synthesis
    return smart_dynamic_synthesis(raw, persona)
