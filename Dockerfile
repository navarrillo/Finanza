FROM python:3.13-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app
# Runtime security updates:
# - zlib1g (CVE-2026-76844, CVE-2026-85091)
# - glibc (CVE-2026-19499, CVE-2026-5435, CVE-2026-136270, CVE-2026-84243)
# - OpenSSL (openssl, libssl3t64, openssl-provider-legacy >= 3.5.10-1~deb13u1)
# - shadow-utils (login.defs, passwd >= 1:4.17.5-0+deb13u1; CVE-2026-150246 / DSA-6714-1)
RUN set -eu; \
    apt-get update; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends --only-upgrade \
        zlib1g \
        libc6 \
        libc-bin \
        openssl \
        libssl3t64 \
        openssl-provider-legacy \
        login.defs \
        passwd; \
    for spec in \
        'zlib1g=1:1.3.dfsg+really1.3.1-1+deb13u1' \
        'libc6=2.41-12+deb13u6' \
        'libc-bin=2.41-12+deb13u6' \
        'openssl=3.5.10-1~deb13u1' \
        'libssl3t64=3.5.10-1~deb13u1' \
        'openssl-provider-legacy=3.5.10-1~deb13u1' \
        'login.defs=1:4.17.5-0+deb13u1' \
        'passwd=1:4.17.5-0+deb13u1'; do \
        pkg="${spec%%=*}"; \
        min="${spec#*=}"; \
        status="$(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null || true)"; \
        ver="$(dpkg-query -W -f='${Version}' "$pkg" 2>/dev/null || true)"; \
        if [ "$status" != "installed" ] || ! dpkg --compare-versions "$ver" ge "$min"; then \
            echo "Security version check failed for $pkg: status='$status' version='$ver' required>=$min" >&2; \
            exit 1; \
        fi; \
    done; \
    rm -rf /var/lib/apt/lists/*
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt && useradd --uid 10001 --create-home appuser
COPY app ./app
COPY scripts/manage_auth.py ./scripts/manage_auth.py
USER 10001:10001
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/healthz', timeout=2)"
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--no-access-log", "--proxy-headers", "--no-server-header"]
