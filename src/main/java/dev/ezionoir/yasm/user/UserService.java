package dev.ezionoir.yasm.user;

import dev.ezionoir.yasm.user.dto.CreateUserRequest;
import dev.ezionoir.yasm.user.exception.EmailTakenException;
import dev.ezionoir.yasm.user.exception.InvalidUsernameException;
import dev.ezionoir.yasm.user.exception.UsernameTakenException;
import lombok.RequiredArgsConstructor;
import org.hibernate.exception.ConstraintViolationException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class UserService {
    private final UserRepository userRepo;
    private final PasswordEncoder passwordEncoder;

    public void createUser(CreateUserRequest req) {
        String hashedPassword = passwordEncoder.encode(req.password());

        User user = new User();
        user.setUsername(req.username());
        user.setEmail(req.email());
        user.setPasswordHash(hashedPassword);
        user.setDisplayName(req.displayName());

        try {
            userRepo.saveAndFlush(user);
        } catch (DataIntegrityViolationException e) {
            if (e.getCause() instanceof ConstraintViolationException cve) {
                switch (cve.getConstraintName()) {
                    case "uniq_users_username" -> throw new UsernameTakenException();
                    case "uniq_users_email" -> throw new EmailTakenException();
                    case "ck_users_valid_username" -> throw new InvalidUsernameException();
                    default -> {}
                }
            }
            throw e;
        }
    }
}
