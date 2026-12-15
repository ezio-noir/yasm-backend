package dev.ezionoir.yasm.user.validation;

import static dev.ezionoir.yasm.common.validation.ConstraintViolations.reject;

import jakarta.validation.ConstraintValidator;
import jakarta.validation.ConstraintValidatorContext;

import java.util.regex.Pattern;

public class UsernameValidator implements ConstraintValidator<ValidUsername, String> {
    private static final int MIN_LENGTH = 3;
    private static final int MAX_LENGTH = 20;
    private static final Pattern ALLOWED = Pattern.compile("[A-Za-z0-9_]+");

    @Override
    public boolean isValid(String value, ConstraintValidatorContext context) {
        if (value == null || value.isBlank()) {
            return reject(context, "is required");
        }
        if (value.length() < MIN_LENGTH || value.length() > MAX_LENGTH) {
            return reject(context, String.format("must be %d-%d characters", MIN_LENGTH, MAX_LENGTH));
        }
        if (!ALLOWED.matcher(value).matches()) {
            return reject(context, "may contain only English letters, digits and underscores");
        }
        return true;
    }
}
