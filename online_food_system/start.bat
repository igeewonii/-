@echo off
chcp 65001 >nul
cd /d C:\Users\29415\online_food_system
echo ========================================
echo   外卖订单管理系统
echo   打开浏览器访问 http://127.0.0.1:5000
echo ========================================
python -c "import sys, io; sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8'); from app import app; app.run(host='0.0.0.0', port=5000, debug=False)"
pause
