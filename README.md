# Pocket Casino VIP 2.0 — Godot 4.3 / Wear OS

Офлайн-игра для круглых экранов смарт-часов Wear OS, включая Galaxy Watch 4. В сборке 52 мини-игры, сюжетная кампания, процедурная атмосфера VIP-клуба, анимированные игровые поля и только виртуальные бесплатные фишки. Реальных денег, ставок и микротранзакций нет.

## Получение APK через GitHub Actions

1. Создайте репозиторий GitHub, например `PocketCasinoVIP`.
2. Распакуйте архив проекта и загрузите **содержимое** папки `PocketCasinoVIP` в корень репозитория. В корне должны находиться `project.godot`, `export_presets.cfg`, `scripts/`, `games/`, `scenes/`, `shaders/` и скрытая папка `.github/`.
3. Отправьте файлы в ветку `main` или `master`. Через git из папки проекта:

   ```bash
   git init
   git add .
   git commit -m "Pocket Casino VIP 2.0"
   git branch -M main
   git remote add origin https://github.com/<ваш-ник>/PocketCasinoVIP.git
   git push -u origin main
   ```

4. Откройте **Actions → Build Godot APK (Wear OS)**. Workflow скачивает Godot 4.3 и export templates, подготавливает Android SDK API 34 / Build Tools 34.0.0 и Java 17, импортирует проект, загружает ресурсы через `scripts/validate_all_resources.gd` и экспортирует APK.
5. Готовый `PocketCasinoVIP-wear.apk` будет в **Actions → выбранный запуск → Artifacts → PocketCasinoVIP-wear**. Артефакт хранится 30 дней; Для pull request и ручного запуска workflow также создаёт APK для проверки.

## Установка на Galaxy Watch 4

Включите отладку ADB по Wi-Fi на часах, подключитесь с компьютера и установите debug APK:

```bash
adb connect <IP_часов>:5555
adb install -r PocketCasinoVIP-wear.apk
```

APK подписывается временным debug keystore CI. Для публикации в магазине нужен собственный ключ релизной подписи и отдельная проверка требований Wear OS.

## Состав игры

### 52 игры

- `g01`–`g06`: Megaways VIP, Cascade 6, Hold & Win, Book of VIP, Dragon Tower (10 этажей), Limbo 10K.
- `g07`–`g22`: оригинальные игры проекта — монета, кости, сапёр, Crash, колесо, напёрстки, блэкджек, видеопокер, баккара, Hi-Lo, рулетка, Plinko, Keno, дартс, сейф и Derby.
- `g23`–`g46`: Aviator с двумя независимыми ставками и историей, Sic Bo, Scratch, пенальти, Blackjack Pro со split/insurance/double, Texas Hold'em, Casino War, Red Dog, Crazy Wheel, 10-ступенчатая лестница, Coin Streak, Lotto 6/36, Pachinko, Dice Slider, Diamonds, RPS, Russian Roulette, Goal Mines, Balloon, Fish Hunter, Andar Bahar, Dragon Tiger, Arena и Mega Ball.
- `g47`–`g52`: дополнительные слоты Wild Jackpot, Super Scatter, Ancient Gods, Mega Money, Neon Respin и Jackpot Cascade. У них собственные бонусные функции, Wild/Scatter, фриспины или респины и Bonus Buy.

### Системы и ресурсы

| Часть | Реализация |
|---|---|
| Экономика и крупные суммы | `scripts/GameState.gd`: `float`, суффиксы K/M/B/T/Qa/Qi и расширенный формат |
| Общая игровая система | `scripts/base_game.gd`, `scripts/advanced_game.gd` |
| Слоты и бонусы | `scripts/slot_base.gd`, `scripts/reel.gd`, `games/g01`–`g06`, `g47`–`g52` |
| Адаптация круглого дисплея | `scripts/SafeAreaAdapter.gd`, квадратный viewport 400×400 и canvas-item stretch |
| Атмосфера и портреты | `scripts/club_atmosphere.gd`, `scripts/portrait.gd`, `shaders/bg.gdshader` |
| Псевдо-3D и эффекты | `shaders/pseudo_3d.gdshader`, `shaders/coin_flip.gdshader`, `scripts/Fx.gd` |
| История и боссы | `scripts/story.gd`, `scripts/story_data.gd`, `scripts/story_duel.gd` |
| Headless проверка | `scripts/validate_all_resources.gd` |

### Прогрессия и сохранения

Баланс, ставки и денежные выплаты используют `float` с верхней границей `1e308`; форматирование компактное, с суффиксами. Слоты хранят собственный прогресс ранга 1–10. Сохранение находится в `user://savegame.dat`. Прокачка, уровень, VIP-джекпот, настройки и сюжетный выбор сохраняются между запусками.

## Проверка и ограничения

CI запускает импорт проекта, ресурсный валидатор, headless-запуск основной сцены и Android export. В текущей рабочей среде не установлены Godot, Android SDK и export templates, поэтому APK локально не собран и не проверен запуском движка. После push нужно смотреть результат именно в GitHub Actions; успешная статическая проверка сама по себе не доказывает FPS на физическом часах. Производительность и сенсорные жесты следует измерить на Galaxy Watch 4.
