package dev.ezionoir.yasm.user.dto;

public record CreateUserRequest(
    String username,
    String email,
    String displayName,
    String password
) {
}
