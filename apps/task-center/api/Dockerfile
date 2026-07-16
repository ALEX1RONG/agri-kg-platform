# Purpose: flow-api image — Task Center list + run graph JSON.
# Module: apps.task-center.api
# Public: compose service flow-api

ARG PIP_INDEX_URL=https://mirrors.aliyun.com/pypi/simple/

FROM python:3.12-slim

ARG PIP_INDEX_URL=https://mirrors.aliyun.com/pypi/simple/

WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

COPY requirements.txt .
RUN pip install \
    -i "${PIP_INDEX_URL}" \
    --trusted-host mirrors.aliyun.com \
    --no-cache-dir \
    -r requirements.txt

COPY *.py ./

CMD ["sh", "-c", "uvicorn main:app --host ${BIND_HOST} --port ${API_PORT}"]
