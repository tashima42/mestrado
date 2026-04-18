library(igraph)

file_path <- "../aids-blog/AIDSBlog.txt"

edges_df <- read.table(file_path, header = FALSE)

aids_graph <- graph_from_data_frame(d = edges_df, directed = TRUE)

summary(aids_graph)

plot(aids_graph)

print(paste("Number of vertices (blogs):", vcount(aids_graph)))
print(paste("Number of edges (citations):", ecount(aids_graph)))

degree(aids_graph)
mean(degree(aids_graph))

# ==============================================================================
# RESPOSTAS ÀS QUESTÕES
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. Qual a representação adotada?
# a. Que dados foram considerados como nós, arestas, pesos, e por quê?
# ------------------------------------------------------------------------------
# NÓS (Vértices): Representam os blogs únicos (aprox. 146). 
# ARESTAS (Links): Representam as citações direcionadas (o 'blogroll'). Se o blog A cita o B, há uma aresta A -> B.
# PESOS: A rede original não possui pesos explícitos. O igraph a tratará como "unweighted" (peso 1 para cada conexão existente).
# POR QUÊ?: Essa representação mapeia perfeitamente o fluxo de informação e a influência na web. 
# Links direcionados são cruciais aqui porque a citação não é necessariamente recíproca na internet.


# ------------------------------------------------------------------------------
# 2. Qual a melhor forma de visualizar a rede complexa?
# a. Usar layouts diferentes para melhor visualizar a conectividade dos nós
# ------------------------------------------------------------------------------
# A melhor forma depende do que se quer destacar. Algoritmos baseados em forças 
# (force-directed) são ideais para mostrar clusters e hubs.
par(mfrow=c(1,2)) # Dividir a tela em 2 para comparação

# Fruchterman-Reingold: Tenta distribuir os nós uniformemente, puxando nós conectados para perto.
plot(aids_graph, layout = layout_with_fr(aids_graph), 
     vertex.size=4, vertex.label=NA, edge.arrow.size=0.2, 
     main="Fruchterman-Reingold")

# Kamada-Kawai: Minimiza a "energia" do sistema baseado em distâncias de caminho mínimo.
plot(aids_graph, layout = layout_with_kk(aids_graph), 
     vertex.size=4, vertex.label=NA, edge.arrow.size=0.2, 
     main="Kamada-Kawai")

par(mfrow=c(1,1)) # Resetar layout de plotagem


# ------------------------------------------------------------------------------
# 3. Qual a distribuição de valores das seguintes métricas:
# a. Grau/grau ponderado
# b. Caminho/caminho ponderado
# c. Coeficiente de clusterização (transitividade)
# ------------------------------------------------------------------------------
par(mfrow=c(1,3))

# a. Distribuição de Grau (Degree) - Quantidade de links (in/out)
deg <- degree(aids_graph, mode = "all")
deg_dist <- degree_distribution(aids_graph, mode = "all")
plot(deg_dist, type="b", pch=19, col="blue", 
     main="a. Dist. de Graus", xlab="Grau", ylab="Densidade")

# b. Distribuição de Caminho Mínimo (Shortest Path)
# Calcula a distância entre todos os pares de nós
dist_matrix <- distances(aids_graph, mode = "out")
# Filtra apenas os caminhos possíveis (ignora infinito em nós desconectados)
caminhos_validos <- dist_matrix[is.finite(dist_matrix) & dist_matrix > 0]
hist(caminhos_validos, breaks=20, col="lightgreen", 
     main="b. Dist. Caminhos Mínimos", xlab="Distância", ylab="Frequência")

# c. Coeficiente de Clusterização Local (Transitividade)
# Mede a probabilidade de dois vizinhos de um nó também estarem conectados
trans_local <- transitivity(aids_graph, type = "local", isolates = "zero")
hist(trans_local, breaks=20, col="coral", 
     main="c. Coef. Clusterização", xlab="Transitividade", ylab="Frequência")

par(mfrow=c(1,1))


# ------------------------------------------------------------------------------
# 4. Qual o tipo de agrupamento (formação de comunidades) melhor se encaixa?
# ------------------------------------------------------------------------------
# Como a rede é direcionada, algoritmos que dependem de passeios aleatórios 
# (Random Walks) ou fluxo de informação são os mais adequados.
# O método Walktrap é excelente para redes direcionadas sem pesos extremos.
comunidades <- cluster_walktrap(aids_graph)
plot(comunidades, aids_graph, vertex.size=5, vertex.label=NA, edge.arrow.size=0.1, 
     main="Comunidades Detectadas (Walktrap)")

cat("Número de comunidades detectadas:", length(comunidades), "\n")
cat("Modularidade:", modularity(comunidades), "\n\n")


# ------------------------------------------------------------------------------
# 5. Qual o nó mais importante e por quê?
# ------------------------------------------------------------------------------
# Para redes de citação/web, a métrica mais relevante é o PageRank (avalia não
# só quantos links o blog recebe, mas a importância de quem está linkando).
pr <- page_rank(aids_graph)$vector
no_mais_importante <- which.max(pr)

cat("5. Nó mais importante (PageRank):", names(no_mais_importante), "\n")
cat("- Por quê? Porque ele é citado por outros blogs que também são muito citados. Ele é a principal autoridade da rede.\n\n")


# ------------------------------------------------------------------------------
# 6. Qual a aresta mais importante e por quê?
# ------------------------------------------------------------------------------
# A métrica "Edge Betweenness" indica as arestas que mais agem como pontes 
# no menor caminho entre diferentes pares de nós.
edge_bet <- edge_betweenness(aids_graph, directed = TRUE)
aresta_idx <- which.max(edge_bet)
aresta_importante <- E(aids_graph)[aresta_idx]

cat("6. Aresta mais importante (Edge Betweenness) índice:", aresta_idx, "\n")
cat("- Por quê? Esta aresta (link) atua como uma 'ponte' estrutural vital. Se removida, o fluxo de informação entre comunidades distantes de blogs seria severamente prejudicado.\n\n")


# ------------------------------------------------------------------------------
# 7. Qual o diâmetro da rede?
# ------------------------------------------------------------------------------
# O diâmetro é o caminho mais longo entre todos os menores caminhos possíveis.
diametro <- diameter(aids_graph, directed = TRUE, weights = NA)
cat("7. Diâmetro da rede:", diametro, "saltos (arestas).\n\n")


# ------------------------------------------------------------------------------
# 8. Como você classificaria a rede? (Aleatória, mundo pequeno, escala-livre)
# ------------------------------------------------------------------------------
cat("8. Classificação da Rede:\n")

# Testando se é Escala-Livre (Power Law Distribution)
ajuste_pl <- fit_power_law(deg)
cat("- É Escala-Livre? P-value da Lei de Potência:", ajuste_pl$KS.p, "\n")
if(ajuste_pl$KS.p > 0.05) {
  cat("  -> Sim, comporta-se como escala-livre. Típico da Web: poucos blogs ('hubs') têm muitos links, muitos blogs têm poucos links.\n")
}

# Testando se é Mundo Pequeno (Small-World)
caminho_medio <- mean_distance(aids_graph, directed=TRUE)
transitividade_global <- transitivity(aids_graph, type="global")
cat("- É Mundo Pequeno? Caminho Médio:", round(caminho_medio, 2), " | Transitividade:", round(transitividade_global, 3), "\n")
cat("  -> Redes da web geralmente apresentam características de Mundo Pequeno (alta clusterização local e caminho médio curto em relação ao tamanho N).\n\n")


# ------------------------------------------------------------------------------
# 9. Há alguma informação subjacente que você vislumbrou na rede?
# ------------------------------------------------------------------------------
# Imprimimos a reflexão analítica.
cat("9. Informações Subjacentes Vislumbradas:\n")
cat("Ao analisar redes de blogs de suporte a pacientes (como AIDS), observamos dinâmicas sociológicas claras:\n")
cat("a) Core-Periphery (Centro-Periferia): Provavelmente existe um 'núcleo' de blogs ativistas/médicos que se citam mutuamente gerando alto page-rank, cercados por blogs pessoais (diários de pacientes) na periferia que citam o núcleo, mas raramente são citados de volta.\n")
cat("b) Câmaras de Eco / Apoio Nichado: A formação de comunidades pelo algoritmo Walktrap pode revelar grupos que se unem não pelo tema geral (AIDS), mas por subtemas: estágio da doença, região geográfica, ou grupos demográficos específicos.\n")