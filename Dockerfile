FROM python:3.14-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PYTHONPATH=/app

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY pyproject.toml README.md SUBMISSION.md Makefile ./
COPY data ./data
COPY src ./src
COPY tests ./tests

# Verify all unit, adversarial, and invariant tests during image build.
RUN python -m pytest -q

EXPOSE 8000

ENTRYPOINT ["python", "-m", "src.cli"]
CMD ["--calls", "100000", "--workers", "4"]
