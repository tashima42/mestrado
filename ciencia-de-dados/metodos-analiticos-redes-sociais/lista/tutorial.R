require(igraph)

df1 <- data.frame(
  from = c('STOP1', 'STOP2', 'STOP3', 'STOP4', 'STOP5',
           'STOP6', 'STOP7', 'STOP8', 'STOP9', 'STOP10'),
  to = c('STOP2', 'STOP3', 'STOP4', 'STOP5', 'STOP6',
         'STOP7', 'STOP8', 'STOP9', 'STOP10', 'STOP1'))
line_1 <- graph_from_data_frame(df1)
line_1
summary(line_1)
plot(line_1)

vcount(line_1)
ecount(line_1)
V(line_1)
V(line_1)$name
E(line_1)
as_adjacency_matrix(line_1)
line_1 <- graph_from_data_frame(df1, directed = FALSE)
E(line_1)
as_adj(line_1)
plot(line_1)
ends(line_1, es = E(line_1))
E(line_1)[.from('STOP1')]
ends(line_1, es = E(line_1)[.from('STOP1')])
ends(line_1, es = 5)
V(line_1)
V(line_1)[1]$name <- 'START_STOP'
plot(line_1)
V(line_1)['START_STOP']$name <- 'STOP1'
plot(line_1)


# PT

df2 <- data.frame(
  from = c('STOP1', 'STOP11', 'STOP12', 'STOP6', 'STOP13',
           'STOP14', 'STOP15', 'STOP7', 'STOP16', 'STOP17',
           'STOP18', 'STOP19'),
  to = c('STOP11', 'STOP12', 'STOP6', 'STOP13', 'STOP14',
         'STOP15', 'STOP7', 'STOP16', 'STOP17', 'STOP18',
         'STOP19', 'STOP1'))
line_2 <- graph_from_data_frame(df2, directed = FALSE)
df3 <- data.frame(
  from = c('STOP11', 'STOP20', 'STOP10', 'STOP19', 'STOP21',
           'STOP22', 'STOP23', 'STOP24', 'STOP25', 'STOP2'),
  to = c('STOP20', 'STOP10', 'STOP19', 'STOP21', 'STOP22',
         'STOP23', 'STOP24', 'STOP25', 'STOP2', 'STOP11'))
line_3 <- graph_from_data_frame(df3, directed = FALSE)
df4 <- data.frame(
  from = c('STOP1', 'STOP2', 'STOP25', 'STOP30', 'STOP31',
           'STOP32', 'STOP33', 'STOP34'),
  to = c('STOP2', 'STOP25', 'STOP30', 'STOP31', 'STOP32',
         'STOP33', 'STOP34', 'STOP1'))
line_4 <- graph_from_data_frame(df4, directed = FALSE)
all_lines = line_1 + line_2 + line_3 + line_4

all_lines_stops <- union(
  V(line_1)$name, union(V(line_2)$name,
                        union(V(line_3)$name, V(line_4)$name)))
df <- data.frame(
  from = c(ends(line_1, es = E(line_1))[,1],
           ends(line_2, es = E(line_2))[,1],
           ends(line_3, es = E(line_3))[,1],
           ends(line_4, es = E(line_4))[,1]),
  to = c(ends(line_1, es = E(line_1))[,2],
         ends(line_2, es = E(line_2))[,2],
         ends(line_3, es = E(line_3))[,2],
         ends(line_4, es = E(line_4))[,2]),
  color = c(rep('gray', ecount(line_1)),
            rep('yellow', ecount(line_2)),
            rep('red', ecount(line_3)),
            rep('blue', ecount(line_4))))
all_lines_multi <- graph_from_data_frame(df, directed = FALSE)
plot(all_lines_multi, edge.width = 4)

simplify(all_lines_multi)
all_lines
simplify(all_lines_multi) - all_lines

line_1_p <- make_full_graph(vcount(line_1))
V(line_1_p)$name <- V(line_1)$name
line_2_p <- make_full_graph(vcount(line_2))
V(line_2_p)$name <- V(line_2)$name
line_3_p <- make_full_graph(vcount(line_3))
V(line_3_p)$name <- V(line_3)$name
line_4_p <- make_full_graph(vcount(line_4))
V(line_4_p)$name <- V(line_4)$name
# %u% does the same as +
all_lines_p <- line_1_p %u% line_2_p %u% line_3_p %u% line_4_p
plot(all_lines_p)

all_lines_stops_p <- V(all_lines_p)
df_p <- data.frame(
  from = c(ends(line_1_p, es = E(line_1_p))[,1],
           ends(line_2_p, es = E(line_2_p))[,1],
           ends(line_3_p, es = E(line_3_p))[,1],
           ends(line_4_p, es = E(line_4_p))[,1]),
  to = c(ends(line_1_p, es = E(line_1_p))[,2],
         ends(line_2_p, es = E(line_2_p))[,2],
         ends(line_3_p, es = E(line_3_p))[,2],
         ends(line_4_p, es = E(line_4_p))[,2]),
  color = c(rep('gray', ecount(line_1_p)),
            rep('yellow', ecount(line_2_p)),
            rep('red', ecount(line_3_p)),
            rep('blue', ecount(line_4_p))))
all_lines_p_multi <- graph_from_data_frame(
  df_p, directed = FALSE)
plot(all_lines_p_multi, edge.width = 4)

# random network
g_random <- sample_gnp(50, 1/10)
plot(g_random, edge.width = 4)
# scale-free/barabasi-albert model
g_scale_free <- barabasi.game(50, directed = FALSE)
plot(g_scale_free, edge.width = 4)
# small-world
g_small_world <- sample_smallworld(1, 50, 5, 0.05)
plot(g_small_world, edge.width = 4)


# degree
degree(g_random)
degree(g_scale_free)
degree(g_small_world)
mean(degree(g_random))
mean(degree(g_scale_free))
mean(degree(g_small_world))
V(g_random)$size = degree(g_random) * 2
plot(g_random, edge.width = 4)
V(g_scale_free)$size = degree(g_scale_free) * 2
plot(g_scale_free, edge.width = 4)
V(g_small_world)$size = degree(g_small_world) * 2
plot(g_small_world, edge.width = 4)

# shortest path length
mean_distance(g_random)
mean_distance(g_scale_free)
mean_distance(g_small_world)
diameter(g_random)
diameter(g_scale_free)
diameter(g_small_world)
distances(all_lines)[1:10, 1:10]
distances(all_lines, 'STOP1', 'STOP3')
result <- shortest_paths(all_lines, 'STOP14', 'STOP31',
                       output = 'epath')
all_lines_path <- all_lines
E(all_lines_path)$color = 'gray'
E(all_lines_path)$width = '2'
E(all_lines_path)[result$epath[[1]]]$color = 'red'
E(all_lines_path)[result$epath[[1]]]$width = '4'
plot(all_lines_path)
rm(all_lines_path)

# centrality
betweenness(all_lines_multi)
closeness(all_lines_multi)
all_lines_centrality <- all_lines_multi
V(all_lines_centrality)$size <- 
betweenness(all_lines_centrality)/5
plot(all_lines_centrality, edge.width = 4)
all_lines_centrality <- all_lines_p_multi
V(all_lines_centrality)$size <- 
closeness(all_lines_centrality)*1000
plot(all_lines_centrality, edge.width = 4)

# transitivy
transitivity(g_random, type = 'global')
transitivity(g_smallworld, type = 'global')
transitivity(g_scale_free, type = 'global')
mean(transitivity(g_scale_free, type = 'local')
all_lines_transitivity <- all_lines
V(all_lines_transitivity)$size <-  transitivity(all_lines_transitivity, 'local') * 100
plot(all_lines_transitivity, edge.width = 4)

#modularity
my_members <- cluster_edge_betweenness(all_lines)
length(my_members)
plot(my_members, all_lines)
membership(my_members)
modularity(my_members)
my_members <- cluster_walktrap(all_lines)
length(my_members)
plot(my_members, all_lines)
membership(my_members)
modularity(my_members)
