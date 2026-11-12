# --- Build ---
FROM eclipse-temurin:27-jdk AS build
WORKDIR /app

COPY .mvn/ .mvn
COPY mvnw pom.xom ./
RUN ./mvnw dependency:go-offline

COPY src src
RUN ./mvnw package -DskipTests

# --- Runtime ---
FROM eclipse-temurin:27-jre
WORKDIR /app

RUN useradd -r -u 1001 appuser
USER appuser

COPY --from=build /app/target/*.jar app.jar

EXPOSE 8080
ENTRYPOINT [ "java", "-jar", "app.jar" ]