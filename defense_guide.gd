extends TabContainer

## A shared guide for the lobby and the in-battle help panel.
const TOPICS := {
	"시작하기": """[b]첫 타워 세우기[/b]
• 빈 바닥을 좌클릭하면 나백수가 선택됩니다.
• 전장을 우클릭하면 나백수가 자동으로 선택되고 그곳으로 이동합니다.
• 빈 발판을 좌클릭하고 기본 단축키 [b]Q[/b]를 누르면 100골드로 랜덤 타워를 설치합니다. 발판이 멀면 나백수가 설치 범위까지 이동한 뒤 자동으로 짓습니다.
• 설치가 끝나면 다음 발판을 클릭해 이어서 지을 수 있습니다. 이동 중 새 설치 명령은 대기 중인 명령을 바꾸고, 우클릭 이동은 취소합니다.

[b]화면 둘러보기[/b]
마우스를 화면 끝으로 가져가면 시야가 움직입니다. 휠로 확대·축소하고 Shift+휠로 각도를 조절할 수 있습니다. 속도와 단축키는 설정 → 조작에서 바꿀 수 있습니다.""",
	"타워": """[b]어디에 놓을까요?[/b]
적은 왼쪽 위에서 나와 위쪽·가운데·아래쪽 길을 차례로 지나갑니다. 적을 더 일찍 잡고 싶다면 입구 가까이에, 새는 적을 막고 싶다면 출구 가까이에 타워를 놓아 보세요.

[b]옮기고 합치기[/b]
타워를 좌클릭한 채 다른 발판까지 끌어 놓으세요. 대상 발판에 타워가 있으면 자리를 바꿉니다. 최종 등급인 레전드는 이동하거나 교환할 수 없습니다.
같은 종류·등급의 타워가 두 기라면 기본 단축키 [b]W[/b]로 합성할 수 있습니다. 등급은 노멀 → 레어 → 유니크 → 에픽 → 레전드 순서입니다. 판매는 기본 [b]R[/b]입니다.""",
	"시설": """[b]강화소 · 기본 1번[/b]
골드 100개를 다이아 1개로 바꿀 수 있습니다. 다이아로 근접·원거리·범위 중 지금 많이 쓰는 타워 계열을 강화해 보세요.

[b]전당포 · 기본 2번[/b]
현상금 보스를 추가로 소환할 수 있습니다. 5라운드쯤 길가에 타워를 여럿 배치했다면 1단계 흑뿔 맹수부터 도전해 보세요. 흑뿔 맹수는 공격 속성에 따른 피해 감소가 적습니다. 보스가 출구에 도달하면 라이프를 9 잃고, 같은 보스를 다시 소환하려면 5분을 기다려야 합니다.""",
	"전투": """[b]라이프를 지키세요[/b]
왼쪽 위 산호빛 포털에서 적이 나오고, 오른쪽 아래 민트빛 포털에 도착하면 라이프가 줄어듭니다. 라이프가 0이면 패배하고, 40라운드까지 방어하면 승리합니다.

[b]적이 잘 안 잡힐 때[/b]
동물계는 근접, 인간계는 원거리, 신계는 범위 피해를 절반만 받습니다. 구미호의 여우불로 앞선 적을 늦추고, 적이 모이면 도깨비의 방망이 충격파로 한꺼번에 공격해 보세요.

[b]다음 라운드 준비[/b]
준비 시간이 끝나면 자동으로 적이 나오고, 기본 [b]S[/b]를 누르면 바로 시작합니다. 라운드를 막으면 200골드를 받으며, 10라운드마다 보스가 나옵니다. 오른쪽 아래 배속 버튼을 누르면 x1, x2, x3이 순서대로 바뀝니다."""
}

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	for topic in TOPICS:
		var page := MarginContainer.new()
		page.name = topic
		for side in ["left", "right", "top", "bottom"]:
			page.add_theme_constant_override("margin_" + side, 8)
		add_child(page)
		var body := RichTextLabel.new()
		body.bbcode_enabled = true
		body.add_theme_font_size_override("normal_font_size", 14)
		body.add_theme_font_size_override("bold_font_size", 15)
		body.add_theme_color_override("default_color", Color("e9e0c7"))
		body.text = TOPICS[topic]
		page.add_child(body)
