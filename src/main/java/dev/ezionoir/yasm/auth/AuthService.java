package dev.ezionoir.yasm.auth;

import dev.ezionoir.yasm.auth.dto.RegisterRequest;
import dev.ezionoir.yasm.user.UserService;
import dev.ezionoir.yasm.user.dto.CreateUserRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class AuthService {
    private final UserService userService;

    void register(RegisterRequest req) {
        userService.createUser(new CreateUserRequest(
            req.username(),
            req.displayName(),
            req.email(),
            req.password()
        ));
    }
}
