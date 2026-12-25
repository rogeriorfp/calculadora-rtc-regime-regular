# syntax=docker/dockerfile:1.7

FROM maven:3.10-eclipse-temurin-25 AS builder
WORKDIR /workspace

COPY pom.xml lombok.config ./
COPY calculadora ./calculadora

RUN --mount=type=cache,target=/root/.m2 \
    mvn -B -DskipTests dependency:go-offline

COPY src ./src
RUN --mount=type=cache,target=/root/.m2 \
    mvn -B -DskipTests package

# Extrai camadas e launcher com o jarmode atual do Spring Boot 4.1
RUN java -Djarmode=tools -jar target/api-regime-geral.jar extract --layers --launcher --destination /workspace/extracted

FROM eclipse-temurin:25-jre AS runtime
WORKDIR /app

RUN addgroup --system calculadora-rtc && \
    adduser --system --ingroup calculadora-rtc --uid 10001 calculadora

COPY --from=builder --chown=10001:10001 /workspace/extracted/dependencies/ ./
COPY --from=builder --chown=10001:10001 /workspace/extracted/spring-boot-loader/ ./
COPY --from=builder --chown=10001:10001 /workspace/extracted/snapshot-dependencies/ ./
COPY --from=builder --chown=10001:10001 /workspace/extracted/application/ ./

# Copie apenas se o runtime realmente consumir ./calculadora em disco
COPY --from=builder --chown=10001:10001 /workspace/calculadora ./calculadora

ENV SPRING_PROFILES_ACTIVE=offline \
    JAVA_TOOL_OPTIONS="-XX:+UseContainerSupport -XX:MaxRAMPercentage=75.0"

USER 10001
EXPOSE 8080

ENTRYPOINT ["java", "org.springframework.boot.loader.launch.JarLauncher"]