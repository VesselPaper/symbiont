FROM symbiont-lab:local

# 这一关的旧版链路：只有标准库，不装新依赖
WORKDIR /srv/smuggling
COPY legacy.py /srv/smuggling/legacy.py

EXPOSE 8080 8081 8082
CMD ["python", "legacy.py"]
