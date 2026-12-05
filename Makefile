.PHONY: run test ui docker

run:
	python -m pytest -q
	python -m src.cli --calls 100000 --workers 4

test:
	python -m pytest -v

ui:
	python -m src.cli --serve --host 127.0.0.1 --port 8000

docker:
	docker build -t yubi-voice-safety .
	docker run --rm yubi-voice-safety
