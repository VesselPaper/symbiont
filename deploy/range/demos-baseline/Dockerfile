FROM symbiont-lab:local

# 演示站用 Jinja2 渲染页面：页面在 templates/ 里，前端改版不用动 Python。
# 基础镜像以 app 用户运行，装包要临时切回 root。
USER root
RUN pip install --no-cache-dir jinja2==3.1.6
USER app

WORKDIR /srv/demo
