FROM python:3.12-slim
WORKDIR /app
COPY . /app
CMD ["python", "-u", "/app/router/waechter_autonom.py"]
