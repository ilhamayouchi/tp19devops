package com.example.demo.controller;

import com.example.demo.model.User;
import com.example.demo.repository.UserRepository;
import java.util.List;
import org.springframework.web.bind.annotation.*;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/users")
public class UserController {
    private final UserRepository repository;

    public UserController(UserRepository repository) {
        this.repository = repository;
    }

    public record Registration(String name) {}

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public User create(@RequestBody Registration input) {
        if (input.name() == null || input.name().isBlank() || input.name().length() > 255) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        }
        return repository.save(new User(input.name().strip()));
    }

    @GetMapping
    public List<User> list() {
        return repository.findAll();
    }
}
