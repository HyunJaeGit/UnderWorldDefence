# 저세상 디펜스

나백수로 타워를 설치하고, 같은 타워를 합성해 웨이브를 막는 Godot 타워 디펜스입니다.

## 실행

1. Godot 4.7 프로젝트 관리자에서 `project.godot`을 엽니다.
2. 에셋 가져오기가 끝나면 F5로 로비를 실행합니다.
3. **START**를 눌러 전투를 시작합니다.

## 프로젝트 구성

- `station.gd`는 전투 씬의 객체를 연결합니다.
- `scripts/combat`은 전투 규칙과 밸런스 수치를 관리합니다.
- `scripts/render`, `scripts/input`, `scripts/ui`, `scripts/audio`는 각각 화면 표현, 입력, 인터페이스, 오디오를 담당합니다.
- `assets`에는 실행용 에셋과 편집용 Blender 원본이 있습니다.

[코드 구조와 변경 원칙](docs/code-architecture.md)
