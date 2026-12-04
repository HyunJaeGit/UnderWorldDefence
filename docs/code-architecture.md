# 전투 코드 구조

`main.tscn`의 `station.gd`는 전투에 필요한 모듈을 생성하고 연결한다. 매 프레임 카메라, 전투 갱신, HUD 표시 순서를 관리하며 로비 복귀와 재시작을 처리한다.

| 경로 | 수정할 때 |
| --- | --- |
| `scripts/combat/defense_battle.gd` | 라운드 진행, 적 이동과 피해 판정, 타워 건설·합성·판매, 재화와 라이프 |
| `scripts/combat/tower_catalog.gd` | 타워 이름·모델, 공격 속성, 기본 피해·사거리, 공격 애니메이션과 투사체 설정 |
| `scripts/combat/wave_health.gd` | 일반 적, 라운드 보스, 현상금 보스의 최대 체력 계산 |
| `scripts/render/defense_board.gd` | 전장 배치, 판석 좌표와 메시, 카메라, 화면 좌표를 판석으로 변환하는 로직 |
| `scripts/render/defense_effects.gd` | 모델과 투사체의 화면 표현, 공격 애니메이션, 피격·합성·파괴 효과 |
| `scripts/input/defense_controls.gd` | 단축키, 클릭·드래그, 선택 상태와 나백수 이동 명령 |
| `scripts/ui/defense_hud.gd` · `defense_status_card.gd` | 전투 HUD, 시설 명령 버튼, 상태창과 초상화 |
| `scripts/ui/defense_command_widgets.gd` | 명령 버튼, 자원 아이콘, 비용 툴팁 |
| `scripts/ui/defense_settings.gd` · `scripts/audio/defense_audio.gd` | 설정 저장, 키 설정, BGM과 효과음 |

## 변경 원칙

1. **상태에는 소유자를 하나 둔다.** 판석의 좌표와 메시는 전장이 관리하고, 어느 판석에 타워가 있는지는 전투가 관리한다. 입력은 선택한 대상을 기억하고 판석 번호로 전투 명령을 전달한다.
2. **교전 규칙과 화면 표현의 변경 경로를 나눈다.** 범위 피해의 대상과 피해량은 전투에서 정한다. 충격파 메시와 재생 방식은 이펙트에서 바꾼다.
3. **결과는 신호로 전달한다.** 타워 건설 완료, 알림, 전투 종료를 받은 입력과 HUD는 각각의 상태만 갱신한다. 전투 규칙은 버튼이나 패널을 참조하지 않는다.
4. **타워별 조정값을 한 항목에서 찾을 수 있게 한다.** 사거리와 공격 주기 등을 조정할 때 `TowerCatalog.TOWERS`의 해당 타워 항목부터 확인한다. 타워를 추가할 때는 종류 인덱스에 맞춰 투사체와 초상화도 연결한다.

유닛은 현재 전투 상태와 Godot 노드를 연결하는 딕셔너리로 관리한다. 충돌 범위나 이동 위치를 계산할 때 전투가 이 노드의 좌표를 참조한다.
