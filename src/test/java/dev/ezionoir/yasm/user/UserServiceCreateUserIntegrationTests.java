package dev.ezionoir.yasm.user;

import dev.ezionoir.yasm.IntegrationTest;
import dev.ezionoir.yasm.user.dto.CreateUserRequest;
import dev.ezionoir.yasm.user.exception.EmailTakenException;
import dev.ezionoir.yasm.user.exception.UsernameTakenException;
import org.junit.jupiter.api.RepeatedTest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.*;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Integration tests for <code>UserService</code>'s registration functionality.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.NONE)
@Testcontainers
@IntegrationTest
public class UserServiceCreateUserIntegrationTests {

    @Autowired
    UserService userService;

    /**
     * When there are concurrent registration requests with the same username,
     * only one should success. Others throw <code>UsernameTakenException</code>.
     */
    @RepeatedTest(10)
    void givenSameUsername_whenCreateConcurrently_thenOnlyOneSucceeds() throws Exception {
        int threads = ThreadLocalRandom.current().nextInt(1, 21);
        List<Future<?>> results = runConcurrently(threads, i -> {
            userService.createUser(new CreateUserRequest(
                "test_username",
                "test" + i + "@example.com",
                null,
                "3x4mpl3_P455w0rd"
            ));
        });

        int successes = 0;
        for (var result: results) {
            try {
                result.get();
                ++successes;
            } catch (ExecutionException e) {
                assertInstanceOf(UsernameTakenException.class, e.getCause());
            }
        }

        assertEquals(1, successes);
    }

    /**
     * When there are concurrent registration requests with the same email,
     * only one should success. Others throw <code>EmailTakenException</code>.
     */
    @RepeatedTest(10)
    void givenSameEmail_whenCreateConcurrently_thenOnlyOneSucceeds() throws Exception {
        int threads = ThreadLocalRandom.current().nextInt(1, 21);
        List<Future<?>> results = runConcurrently(threads, i -> {
            userService.createUser(new CreateUserRequest(
                "user_" + i,
                "test@example.com",
                null,
                "3x4mpl3_P455w0rd"
            ));
        });

        int successes = 0;
        for (var result: results) {
            try {
                result.get();
                ++successes;
            } catch (ExecutionException e) {
                assertInstanceOf(EmailTakenException.class, e.getCause());
            }
        }

        assertEquals(1, successes);
    }

    @FunctionalInterface
    private interface IndexedTask {
        void run(int index) throws Exception;
    }

    private static List<Future<?>> runConcurrently(int threads, IndexedTask task) throws InterruptedException {
        CountDownLatch ready = new CountDownLatch(threads);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<?>> results = new ArrayList<>();

        try (var pool = Executors.newFixedThreadPool(threads)) {
            for (int i = 0; i < threads; ++i) {
                final int index = i;
                results.add(pool.submit(() -> {
                    ready.countDown();
                    start.await();
                    task.run(index);
                    return null;
                }));
            }

            try {
                assertTrue(ready.await(5, TimeUnit.SECONDS));
            } finally { // Count down anyway to prevent threads waiting for `start`
                        // in case ready.await fails.
                start.countDown();
            }
        }

        return results;
    }
}
