<!--
CurseForge Project ID: 1736991
CurseForge title: BayzUI Flight Map - Clean Flight Master, Cost & Timer
CurseForge slug: bayzui-flight-map
CurseForge categories: Map & Minimap, Miscellaneous
CurseForge summary (EN): Clean dedicated flight master map displaying taxi points, travel times and flight costs without world map icon clutter.
CurseForge summary (KO): 비행 조련사 대화 시 다른 애드온 아이콘 없이 목적지·요금·예상 비행 시간만 깔끔하게 보여주는 전용 비행 지도.
-->
# BayzUI - Flight Map

**English** · [한국어](#한국어)

When you talk to a flight master (gryphon, wyvern, bat or hippogryph), a dedicated flight map opens instead of the default one for WoW Forever. Every destination shows its name and flight time, the route lights up when you hover it, and a list next to the map lets you search, sort and keep favourites. While you fly, a timer bar counts down to landing and a small mini games window keeps you company.

![Flight map and settings](https://raw.githubusercontent.com/BayzUI/BayzUI-FlightMap/main/docs/images/ui_en.png)

![Settings window](https://raw.githubusercontent.com/BayzUI/BayzUI-FlightMap/main/docs/images/settings_en.png)

*In-game screenshots with the addon set to English. The game client is Korean, so game text such as zone, item and spell names stays Korean. Character and player names and chat text are blurred.*

## Features

### Flight map
- Opens straight away when you talk to a flight master (hold **Shift** to see the gossip window instead).
- Short one-line labels beside each flight point with the name. Flight time, fare and zone show on hover, and the time is also in the list. Prefer more detail? Switch to three-line labels with name, zone, fare and time.
- Hover a destination to see the route with a moving light, the fare, the flight time and the number of stops. Click to fly, or turn on a confirmation window first.
- Your current location is green with a pulse; undiscovered and unconnected points are shown faded (optional).
- Drag the title to move the window, **Ctrl + mouse wheel** to resize. Option to zoom into the area that has flight points.

### Map look
- Starts with the game's own continent map. The map button under the map switches to **Auto** (changes with the month), **Spring**, **Summer**, **Autumn**, **Winter** or **Parchment**.
- The seasonal maps show the real terrain with a seasonal sea and a corner decoration, with petals, glints, leaves or snow drifting gently over the map.
- Zone names in your game language with a zone highlight, dungeon entrances with level ranges, and quest turn-in spots for your quest log. Click a marker to pick the nearest flight point.

### Destination list
- Search by part of a name; **Enter** flies to the first reachable result.
- Sort by name, time or fare. Star (★) favourites, and the place you last flew to from this flight master, stay on top.
- Fares you cannot afford are shown in red.

### Flight times
- Times with `~` are estimates from the route distance and flight speed. After you fly a route once, the real time is recorded and shown without `~`. A time another BayzUI user flew on a route you have not flown yet shows `(shared)`.

### Flight timer bar
- Time left, current leg (stop 1/2) and arrival time. A sound and a taskbar flash on arrival, and an optional alert a few seconds before landing.
- Flights started without the flight map, such as quest flights, are shown and timed too.
- Drag to move. It carries on after a `/reload` or reconnect during the flight.

### Mini games
- Minesweeper, Memory, Sliding Puzzle, Solitaire and Sudoku, with difficulty levels, best times and saved boards.
- Opens when a flight starts and closes on landing. Close it during a flight (or untick the box at the bottom) and it stops opening by itself.
- `/bzgames`, or the **Mini Games** button next to the timer bar. Resize by dragging the corner or with Ctrl + mouse wheel.

### World Map
- Alliance (blue), Horde (red) and Neutral (gold) flight masters on the World Map and continent maps, each faction on or off, from a button docked at the bottom-left of the map.

## Gamepad
- With the gamepad UI on, BayzUI windows work with a gamepad: D-pad to move, A (✕) to press, X (□) for right-click, LB/RB to scroll, B (○) to close. A key guide in your pad's button style shows under the window.
- With no game window open, press **View (Back) / Create** to move to the BayzUI frames on screen. Press it again or B to go back.
- On the World Map, View / Create moves to the BayzUI icons at the bottom left.
- To use another button: Key Bindings > AddOns > BayzUI > "Gamepad: move to / leave the BayzUI frames" (with BayzUI-MapFinder installed).

## Record sharing
- Shared by all BayzUI addons and **on by default**: quest NPCs, rare monster sightings, item drops and gathering spots you have seen yourself are shared with other BayzUI users.
- `/bzshare on` / `off`, `/bzshare channel on` / `off`, `/bzshare status`

## Commands
- `/bzfl` (`/efm`, `/비행지도`) — open the settings
- `/bzfl on` · `/bzfl off` — use or stop using the dedicated flight map
- `/bzfl skip` · `labels` · `list` · `all` · `crop` — toggle gossip skipping, labels, the list, undiscovered points, zoom
- `/bzfl bar` · `alert` · `soon [5-120]` — toggle the timer bar, arrival alert, landing-soon alert (and its seconds)
- `/bzfl scale 50-120` · `alpha 0-70` · `reset` — window size, transparency, reset positions
- `/bzfl lang <auto|ko|en|de|fr|es|ru|zhcn|zhtw>` — display language
- `/bzfl season <plain|auto|spring|summer|autumn|winter|parchment>` · `fx` — map look, season effects on/off
- `/bzfl edit` · `edit reset` — move labels by hand, restore default spots
- `/bzgames` (`/미니게임`) — open or close the mini games

Languages: English, 한국어, Deutsch, Français, Español, Русский, 简体中文, 繁體中文.

---

## 한국어

비행 조련사(그리폰·와이번·박쥐·히포그리프)와 대화하면 WoW Forever의 기본 비행 지도 대신 전용 비행 지도를 엽니다. 목적지마다 이름과 소요 시간을 보여 주고, 마우스를 올리면 비행 경로가 강조되며, 지도 옆 목록에서 검색·정렬·즐겨찾기를 할 수 있습니다. 비행 중에는 남은 시간 막대와 작은 미니게임 창이 함께합니다.

![비행 지도와 설정창](https://raw.githubusercontent.com/BayzUI/BayzUI-FlightMap/main/docs/images/ui_ko.png)

![설정창](https://raw.githubusercontent.com/BayzUI/BayzUI-FlightMap/main/docs/images/settings_ko.png)

*실제 게임 화면입니다(WoW Forever, 한국어 클라이언트). 캐릭터 · 다른 플레이어 이름과 채팅 내용은 가렸습니다.*

## 기능

### 비행 지도
- 비행 조련사에게 말을 걸면 바로 열립니다(**Shift**를 누른 채 말을 걸면 대화창).
- 비행 지점 옆에 한 줄 이름표(이름). 소요 시간·요금·지역은 마우스를 올리면 나오고, 시간은 오른쪽 목록에도 나옵니다. 설정에서 이름 · 지역 · 요금 · 시간의 세 줄 이름표로 바꿀 수 있습니다.
- 목적지에 마우스를 올리면 경로선과 이동 방향 빛, 요금, 소요 시간, 경유지 수가 나옵니다. 클릭하면 비행하고, 출발 전 확인 창을 켤 수도 있습니다.
- 현재 위치는 초록색과 파동으로, 미발견·미연결 지점은 흐리게 표시합니다(선택).
- 제목 줄을 끌어 이동, **Ctrl + 마우스 휠**로 크기 조절. 비행 지점이 있는 부분만 크게 보는 옵션.

### 지도 모양
- 처음에는 게임 세계 지도의 대륙 그림을 씁니다. 지도 아래 버튼으로 **자동**(달마다 계절), **봄**, **여름**, **가을**, **겨울**, **양피지**로 바꿀 수 있습니다.
- 계절 지도는 실제 지형에 계절 바다와 모서리 장식을 그리고, 꽃잎 · 반짝임 · 낙엽 · 눈이 은은하게 날립니다.
- 게임 언어의 지역 이름과 지역 강조, 던전 입구와 권장 레벨, 퀘스트 목록의 보고 위치를 지도에 표시합니다. 표시를 누르면 가장 가까운 비행 지점을 골라 줍니다.

### 목적지 목록
- 이름 일부로 검색하고 **Enter**를 누르면 첫 번째 비행 가능 목적지로 출발합니다.
- 이름/시간/요금 정렬. 별(★)을 누른 곳과 이 조련사에서 최근에 간 곳이 맨 위에 고정됩니다.
- 소지금보다 비싼 요금은 빨간색입니다.

### 소요 시간
- `약 4분`처럼 `약`이 붙은 시간은 구간 거리와 비행 속도로 계산한 예상 시간입니다. 한 번 날아가면 실제 시간이 기록되어 `약` 없이 표시됩니다. 내가 아직 날지 않은 경로에서 다른 BayzUI 사용자가 기록한 시간에는 `(공유)`가 붙습니다.

### 남은 시간 막대
- 남은 시간, 경유 구간(경유 1/2), 도착 예정 시각. 도착하면 소리와 작업 표시줄 깜빡임으로 알리고, 착륙 몇 초 전 알림도 켤 수 있습니다.
- 퀘스트 비행처럼 비행 지도를 거치지 않고 시작한 비행도 표시하고 시간을 기록합니다.
- 끌어서 옮길 수 있고, 비행 중에 `/reload`하거나 다시 접속해도 이어서 표시됩니다.

### 미니게임
- 지뢰찾기, 짝 맞추기, 퍼즐 맞추기, 솔리테어, 스도쿠. 난이도 선택, 최고 기록, 진행 중인 판 저장.
- 비행을 시작하면 열리고 착륙하면 닫힙니다. 비행 중에 창을 닫거나 창 아래 칸을 끄면 다음부터 자동으로 열지 않습니다.
- `/미니게임` 또는 남은 시간 막대 옆 **미니게임** 버튼. 모서리를 끌거나 Ctrl + 마우스 휠로 크기 조절.

### 세계지도
- 세계지도와 대륙 지도에 얼라이언스(파랑) · 호드(빨강) · 중립(금색) 비행 조련사를 표시하고, 지도 왼쪽 아래 도킹 버튼에서 진영별로 켜고 끕니다.

## 게임패드
- 게임패드 UI를 켜면 BayzUI 창을 패드로 다룰 수 있습니다. 방향키로 이동, A(✕)로 누르기, X(□)로 오른쪽 클릭, LB/RB로 스크롤, B(○)로 닫기입니다. 창 아래에 연결된 패드 모양으로 키 안내가 나옵니다.
- 블리자드 창이 열려 있지 않을 때 **보기(Back) / Create 버튼**을 누르면 화면의 BayzUI 프레임으로 이동합니다. 다시 누르거나 B를 누르면 돌아갑니다.
- 세계지도에서는 보기 / Create 버튼으로 왼쪽 아래 BayzUI 아이콘에 갑니다.
- 다른 버튼을 쓰려면: 설정 > 단축키 > 애드온 > BayzUI > "게임패드: BayzUI 창으로 이동/돌아가기" (BayzUI-MapFinder 설치 시)

## 기록 공유
- 모든 BayzUI 애드온이 함께 쓰며 **기본으로 켜져 있습니다**. 직접 확인한 퀘스트 NPC, 희귀 몬스터 목격, 아이템 드롭, 채집 위치를 다른 BayzUI 사용자와 나눕니다.
- `/bzshare on` / `off` (또는 `/공유`), `/bzshare channel on` / `off`, `/bzshare status`

## 명령어
- `/bzfl` (`/efm`, `/비행지도`) — 설정창 열기
- `/bzfl on` · `/bzfl off` — 전용 비행 지도 켜기 · 끄기
- `/bzfl skip` · `labels` · `list` · `all` · `crop` — 대화창 건너뛰기, 이름표, 목록, 미발견 지점, 확대 보기 켜기/끄기
- `/bzfl bar` · `alert` · `soon [5~120]` — 남은 시간 막대, 도착 알림, 착륙 직전 알림(몇 초 전인지) 설정
- `/bzfl scale 50~120` · `alpha 0~70` · `reset` — 창 크기, 투명도, 위치 초기화
- `/bzfl lang <auto|ko|en|de|fr|es|ru|zhcn|zhtw>` — 표시 언어 변경
- `/bzfl season <plain|auto|spring|summer|autumn|winter|parchment>` · `fx` — 지도 모양, 계절 효과 켜기/끄기
- `/bzfl edit` · `edit reset` — 이름표 위치 직접 옮기기, 처음 위치로
- `/미니게임` (`/bzgames`) — 미니게임 창 열기/닫기

지원 언어: English, 한국어, Deutsch, Français, Español, Русский, 简体中文, 繁體中文.

---

**Support:** If you find this addon useful, you can support its development. [Buy Me a Coffee ☕](https://buymeacoffee.com/qqhrqqhr2)

**후원:** 애드온이 도움이 되셨다면 개발 후원으로 응원해 주세요. [Buy Me a Coffee ☕](https://buymeacoffee.com/qqhrqqhr2)

---

## Part of the BayzUI Suite (19 Modular Addons)

All **BayzUI** addons share a unified look, combat-safe architecture, gamepad navigation, and optional cross-addon integrations:

| Addon | Focus | Slash |
|---|---|---|
| [BayzUI - Bags](https://www.curseforge.com/wow/addons/bayzui-bags) | Categorized bags & empty bag groups, alt bank viewer, AH price history, gold ledger & quick junk bar for WoW Forever. | `/bzbags, /bzb` |
| [BayzUI - Best Gear](https://www.curseforge.com/wow/addons/bayzui-best-gear) | Find BiS & instant gear upgrades for DPS/Tank/Heal with drop sources, crafting, quests, wishlist & 3-color bag arrows. | `/bzgear, /bzbis, /내템` |
| [BayzUI - Buff & Dispel](https://www.curseforge.com/wow/addons/bayzui-buff-dispel) | Compact party & raid grid for one-click class buffs and instant poison/disease/curse/magic dispels, combat-safe. | `/bzbd, /버프해제` |
| [BayzUI - Data](https://www.curseforge.com/wow/addons/bayzui-data) | Shared offline database for the BayzUI suite: items, Forever drops, raids, dungeons, quests, recipes & NPC spots. | `/bzdata` |
| [BayzUI - Druid Forms](https://www.curseforge.com/wow/addons/bayzui-druid-forms) | Smart one-button druid shapeshift automatically choosing aquatic, travel, cat, bear or indoor form with zero taint. | `/bzdf, /드루이드` |
| [BayzUI - Dungeon Guide](https://www.curseforge.com/wow/addons/bayzui-dungeon-guide) | WoW Forever 2D/3D dungeon & raid routes with live in-dungeon position tracking, shortest-path nav, loot & LFG search. | `/bzdg, /bzdrg, /던전` |
| [BayzUI - Error Catcher](https://www.curseforge.com/wow/addons/bayzui-error-catcher) | Lightweight Lua error, taint & blocked-action catcher with clean stack traces and one-click copy for WoW Forever. | `/bzerr, /오류` |
| [BayzUI - Fishing](https://www.curseforge.com/wow/addons/bayzui-fishing) | One-key fishing with automatic lure & rod swap, catch journal, session stats and guild-shared fish pool map markers. | `/bzfish, /낚시` |
| [BayzUI - Flight Map](https://www.curseforge.com/wow/addons/bayzui-flight-map) **(this addon)** | Clean dedicated flight master map displaying taxi points, travel times and flight costs without world map icon clutter. | `/bzfl, /bzflight` |
| [BayzUI - Font Changer](https://www.curseforge.com/wow/addons/bayzui-font-changer) | Customize fonts and scaling independently for game UI, chat frames, floating combat numbers and nameplates (CJK ready). | `/bzfont, /글꼴` |
| [BayzUI - Frame Mover](https://www.curseforge.com/wow/addons/bayzui-frame-mover) | Drag, Ctrl+Wheel resize and permanently save positions for default WoW UI frames with combat-safe layout restoration. | `/bzmv, /bzmove, /창이동` |
| [BayzUI - Group Finder](https://www.curseforge.com/wow/addons/bayzui-group-finder) | Auto-sorted LFG dungeon chat board, easy recruitment poster, watch/ignore player notes & 100% silent addon layer swap. | `/bzgf, /파티찾기` |
| [BayzUI - Map Finder](https://www.curseforge.com/wow/addons/bayzui-map-finder) | Offline world map database for NPCs, mobs, quests, hunter pets, herb/ore heatmaps, road routing & 3D waypoint arrow. | `/bzmf, /bzmap` |
| [BayzUI - Professions](https://www.curseforge.com/wow/addons/bayzui-professions) | Browse learned & unlearned profession recipes in one tabbed window, track alt crafters and inspect reagent usage tooltips. | `/bzpr, /전문기술, /제조법` |
| [BayzUI - Quest](https://www.curseforge.com/wow/addons/bayzui-quest) | All-in-one Forever quest tracker, map pins, auto accept/turn-in, Tier 0.5/1 & Undermine tracker, PvP Hub & XP summary. | `/bzq, /bzquest` |
| [BayzUI - Tooltip](https://www.curseforge.com/wow/addons/bayzui-tooltip) | Modern unified tooltips with live auction prices, 7-day trends, gear score, unit inspect, guild info & alt bag counts. | `/bzt, /bztip, /툴팁` |
| [BayzUI - Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator) | Real-time 9-language chat translator (EN/KO/ZH/JA/RU/DE/FR/ES) with WoW terms, gamer slang dictionary & spam filter. | `/bztr, /번역` |
| [BayzUI - Unit Frames](https://www.curseforge.com/wow/addons/bayzui-unit-frames) | Sleek player, target, focus, pet, party & raid unit frames with threat glow, castbars, heal prediction & raid readiness. | `/bzuf, /유닛프레임` |
| [BayzUI - Utility Bar](https://www.curseforge.com/wow/addons/bayzui-utility-bar) | Auto-grouped utility action bar for potions, food, hearthstone, class buffs, professions & cooldowns with clean styling. | `/bzub, /bzbar` |

## BayzUI 통합 애드온 시리즈 (19종)

모든 **BayzUI** 애드온은 통일된 디자인·전투 안전 구조·게임패드 조작 및 상호 연동을 지원합니다:

| 애드온 | 주요 기능 | 명령어 |
|---|---|---|
| [BayzUI - Bags](https://www.curseforge.com/wow/addons/bayzui-bags) | 분류별 통합 가방·가방 종류별 빈 칸 분류, 부캐 가방·은행, 경매장 시세 그래프·장바구니, 골드 원장, 잡템 빠른 삭제. | `/bzbags, /bzb` |
| [BayzUI - Best Gear](https://www.curseforge.com/wow/addons/bayzui-best-gear) | 직업·레벨별 BiS 및 즉시 업그레이드 장비 탐색, 던전·제작·퀘스트 출처 안내, 위시리스트, 가방 3색 업그레이드 화살표. | `/bzgear, /bzbis, /내템` |
| [BayzUI - Buff & Dispel](https://www.curseforge.com/wow/addons/bayzui-buff-dispel) | 파티·공격대 직업 버프와 독·질병·저주·마법 디버프 해제를 클릭 한 번으로 시전하는 전투 안전 보조 그리드. | `/bzbd, /버프해제` |
| [BayzUI - Data](https://www.curseforge.com/wow/addons/bayzui-data) | BayzUI 애드온들이 함께 쓰는 오프라인 게임 자료 (아이템, Forever 드롭, 던전·레이드, 제조법, 퀘스트, NPC 위치). | `/bzdata` |
| [BayzUI - Druid Forms](https://www.curseforge.com/wow/addons/bayzui-druid-forms) | 단축키 하나로 물속·야외·실내·전투 상황에 맞는 드루이드 변신을 자동 선택하는 전투 안전 원버튼 변신 애드온. | `/bzdf, /드루이드` |
| [BayzUI - Dungeon Guide](https://www.curseforge.com/wow/addons/bayzui-dungeon-guide) | WoW Forever 2D/3D 던전·레이드 공략 경로, 던전 내 실시간 위치 추정·최단 경로 내비게이션, 드롭 필터, LFG 바로가기. | `/bzdg, /bzdrg, /던전` |
| [BayzUI - Error Catcher](https://www.curseforge.com/wow/addons/bayzui-error-catcher) | Lua 오류·애드온 차단·경고를 깔끔한 창에 모아 원클릭으로 복사할 수 있는 경량 오류 수집기. | `/bzerr, /오류` |
| [BayzUI - Fishing](https://www.curseforge.com/wow/addons/bayzui-fishing) | 원버튼 낚시, 자동 미끼·낚싯대 착용, 세션 통계, 어종 도감, 세계지도 낚시 포인트·물고기 떼 공유. | `/bzfish, /낚시` |
| [BayzUI - Flight Map](https://www.curseforge.com/wow/addons/bayzui-flight-map) **(현재 애드온)** | 비행 조련사 대화 시 다른 애드온 아이콘 없이 목적지·요금·예상 비행 시간만 깔끔하게 보여주는 전용 비행 지도. | `/bzfl, /bzflight` |
| [BayzUI - Font Changer](https://www.curseforge.com/wow/addons/bayzui-font-changer) | 게임 UI·채팅창·전투 숫자·이름표의 글꼴과 크기를 각각 자유롭게 바꾸는 다국어(한글/CJK 완벽 대응) 글꼴 변경기. | `/bzfont, /글꼴` |
| [BayzUI - Frame Mover](https://www.curseforge.com/wow/addons/bayzui-frame-mover) | 기본 게임 UI 창을 드래그로 자유롭게 이동·저장하고 Ctrl+마우스 휠로 크기를 조절하는 전투 안전 창 이동기. | `/bzmv, /bzmove, /창이동` |
| [BayzUI - Group Finder](https://www.curseforge.com/wow/addons/bayzui-group-finder) | 채팅 파티 모집 글 던전별 자동 정리, 모집 글 작성기, 관심·차단 플레이어 메모, 채팅 도배 없는 100% 무음 위상 이동. | `/bzgf, /파티찾기` |
| [BayzUI - Map Finder](https://www.curseforge.com/wow/addons/bayzui-map-finder) | 오프라인 월드맵 몬스터·NPC·퀘스트·사냥꾼 야수 검색, 서식지 히트맵, 도로 경로 안내, 시체 웨이포인트 화살표. | `/bzmf, /bzmap` |
| [BayzUI - Professions](https://www.curseforge.com/wow/addons/bayzui-professions) | 전문 기술 창 옆에 배우지 않은 전문 기술 탭을 추가해 전체 제조법·획득처·재료 용도·부캐 보유 기술을 한눈에 확인. | `/bzpr, /전문기술, /제조법` |
| [BayzUI - Quest](https://www.curseforge.com/wow/addons/bayzui-quest) | 퀘스트 추적기·지도 핀·자동 수락/완료(호위 보호), Forever Tier 0.5/1·언더마인 일일·PvP 허브·레벨업 성장 요약. | `/bzq, /bzquest` |
| [BayzUI - Tooltip](https://www.curseforge.com/wow/addons/bayzui-tooltip) | 캐릭터·NPC·아이템·주문·퀘스트 통합 스타일 툴팁, 경매장 시세·7일 추세, 장비 점수·살펴보기, 부캐 보유 수량. | `/bzt, /bztip, /툴팁` |
| [BayzUI - Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator) | 9개 언어(한·영·중·일·러·독·불·스) 실시간 채팅 번역, 와우 용어·게임 은어 사전 내장, 스팸 필터 지원. | `/bztr, /번역` |
| [BayzUI - Unit Frames](https://www.curseforge.com/wow/addons/bayzui-unit-frames) | 내 캐릭터·대상·대상의 대상·주시·소환수·파티·공격대 통합 유닛프레임, 시전바, 위협 강조, 공격대 준비 점검 창. | `/bzuf, /유닛프레임` |
| [BayzUI - Utility Bar](https://www.curseforge.com/wow/addons/bayzui-utility-bar) | 물약·음식·귀환석·전문기술·직업 보조 스킬을 자동 분류해 보여주는 깔끔한 전투 안전 유틸리티 단축바. | `/bzub, /bzbar` |
