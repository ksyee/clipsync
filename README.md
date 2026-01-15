# ClipSync - Windows-WSL Clipboard Image Sync

Windows에서 캡처한 이미지를 WSL 클립보드에 자동으로 동기화합니다.

## 성능 최적화

- **해시 기반 변경 감지**: 클립보드 내용이 실제로 변경된 경우에만 동기화
- **적응형 폴링**: 활동이 없으면 간격이 0.5초→3초로 자동 증가
- **최소한의 PowerShell 호출**: 빠른 해시 체크 후 필요시에만 이미지 추출

## 사용법

### 자동 동기화 (권장)

```bash
# 데몬 시작
./clipboard_watcher.sh start

# 상태 확인
./clipboard_watcher.sh status

# 로그 보기
./clipboard_watcher.sh logs

# 데몬 중지
./clipboard_watcher.sh stop
```

### 수동 동기화

```bash
# Windows에서 캡처 후 실행
./sync_clipboard.sh
```

## 자동 시작 설정 (선택사항)

`~/.bashrc`에 추가:

```bash
# Auto-start clipboard sync
~/wsl-workspace/clipsync/clipboard_watcher.sh start 2>/dev/null
```
