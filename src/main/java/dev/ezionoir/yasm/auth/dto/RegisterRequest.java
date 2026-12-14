package dev.ezionoir.yasm.auth.dto;

public record RegisterRequest(
    String username,
    String email,
    String displayName,
    String password
) {
}
