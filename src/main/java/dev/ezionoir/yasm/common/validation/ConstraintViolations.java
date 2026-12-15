package dev.ezionoir.yasm.common.validation;

import jakarta.validation.ConstraintValidatorContext;

public class ConstraintViolations {
    public static boolean reject(ConstraintValidatorContext context, String message) {
        context.disableDefaultConstraintViolation();
        context.buildConstraintViolationWithTemplate(message).addConstraintViolation();
        return false;
    }
}
