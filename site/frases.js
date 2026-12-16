/* Alma Atelier: a frase do dia. Uma por dia para cada aluno, diferente entre eles.
   Frases com origem conferida, em tradução livre: [frase, autor, de onde vem].
   Para acrescentar, ponha no fim da lista. O sal foi escolhido para que nenhum dos alunos de
   dez/2026 coincida com outro; se a lista mudar de tamanho ou entrar gente nova, dois podem coincidir. */
const FRASES = [
  ["A intensidade com que um tema é apreendido: é isso que faz a beleza na Arte.", "Paula Modersohn-Becker", "Diário, 1899"],
  ["A página está escrita; nenhuma correção é possível.", "Henri Matisse", "Sobre seus desenhos de linha"],
  ["Mil colinas, dez mil vales, pessoas, bambus, árvores: uma única pincelada, e tudo se completa.", "Shitao", "Inscrição em leque, Metropolitan Museum"],
  ["O que conta é o espaço entre as linhas.", "Agnes Martin", "Entrevista de 2002"],
  ["As coisas são mundos inteiros, com seus ritmos e suas órbitas.", "Naum Gabo", "Manifesto Realista, 1920"],
  ["A natureza cria unidade até nas partes de um todo.", "Eugène Delacroix", "Diário, 1857"],
  ["Cada esforço, por mais fugaz que pareça, é um elo na corrente do seu progresso.", "Kimon Nicolaïdes", "The Natural Way to Draw, 1941"],
  ["Não ensinei a pintar, ensinei a ver.", "Josef Albers", "Entrevista à revista Leonardo, 1970"],
  ["O ato criador não é realizado só pelo artista.", "Marcel Duchamp", "O ato criador, 1957"],
  ["Não pinto as coisas. Pinto apenas as diferenças entre as coisas.", "Henri Matisse", ""],
  ["Só se é artista em certos momentos, por um esforço de vontade.", "Edgar Degas", "Segundo Paul Valéry, 1935"],
  ["Ver é compreender.", "Rudolf Arnheim", "Arte e percepção visual"],
  ["Aprenda algo, aplique, passe adiante.", "Ruth Asawa", ""],
  ["Até os setenta anos, nada do que desenhei merecia atenção.", "Katsushika Hokusai", "Cem vistas do monte Fuji, 1834"],
  ["Na Arte não existe obrigação, porque a Arte é livre.", "Wassily Kandinsky", "Do espiritual na Arte, 1911"],
  ["O título de artista, ninguém nos dá. Nós o tomamos.", "Louise Nevelson", ""],
  ["As coisas confusas despertam a mente para novas invenções.", "Leonardo da Vinci", "Tratado da pintura"],
  ["A cor engana o tempo todo.", "Josef Albers", ""],
  ["Que grande coisa são o tom e a cor!", "Vincent van Gogh", "Carta a Theo, 1881"],
  ["Você estuda, aprende, mas guarda a ingenuidade original.", "Henri Matisse", "Revista Time, 1950"],
  ["A Arte é uma garantia de sanidade.", "Louise Bourgeois", "Desenho de 2000, MoMA"],
  ["Enquanto a percepção serve a um fim, ela é limitada.", "Konrad Fiedler", "Sobre o julgamento das obras de Arte"],
  ["Nosso pensamento e nossa percepção são atos criadores.", "Naum Gabo", "Em The Visual Arts Today"],
  ["Uma obra fracassada me interessa tanto quanto uma bem-sucedida.", "Alberto Giacometti", "Entrevista a David Sylvester, 1964"],
  ["Toda forma no mundo diz alguma coisa.", "Wassily Kandinsky", "Do espiritual na Arte, 1911"],
  ["O Desenho não é a forma, é a maneira de ver a forma.", "Edgar Degas", "Segundo Paul Valéry, 1935"],
  ["Trabalhe para aperfeiçoar o espírito.", "Georges Braque", ""],
  ["Progrido muito devagar, pois a natureza se revela a mim de maneiras muito complexas.", "Paul Cézanne", "Carta de 1904"],
  ["O que me interessa é o que o material pode fazer. Por isso continuo explorando.", "Ruth Asawa", ""],
  ["A inspiração vem de uma mente clara.", "Agnes Martin", "Entrevista de 1976"],
  ["Minha ambição se limita a captar algo do que passa.", "Berthe Morisot", "Correspondência"],
  ["O maior prazer do mundo, para mim, é ver algo e depois traduzir como o vejo.", "Ellsworth Kelly", ""],
  ["Aos cento e dez anos, cada ponto e cada linha terão vida.", "Katsushika Hokusai", "Cem vistas do monte Fuji, 1834"],
  ["A Arte não é para ser olhada. É a Arte que olha para nós.", "Josef Albers", "Entrevista de 1968"],
  ["O que espero de uma obra de Arte é que ela me surpreenda.", "Jean Dubuffet", ""],
  ["Cores e formas afirmam com mais precisão do que palavras.", "Georgia O'Keeffe", "Some Memories of Drawings, 1976"],
  ["O estudo desenvolve em nós a visão e nos ensina a ver.", "Paul Cézanne", "Carta a Émile Bernard, 1905"],
  ["Há segurança em meio ao perigo.", "Vincent van Gogh", "Carta a Theo, 1881"],
  ["Escultura é como lavoura: quem persiste consegue fazer bastante coisa.", "Ruth Asawa", ""],
  ["Para mim, tudo está na concepção.", "Henri Matisse", "Notas de um pintor, 1908"],
  ["A necessidade cria a forma.", "Wassily Kandinsky", "Sobre a questão da forma, 1912"],
  ["Mesmo trabalhando diante da natureza, é preciso compor.", "Edgar Degas", ""],
  ["Aprendemos a ouvir vozes: o sim ou o não do nosso material.", "Anni Albers", "One Aspect of Art Work, 1944"],
  ["Não se pode fazer uma pintura perfeita.", "Agnes Martin", "Entrevista a Joan Simon, 1995"],
  ["A forma criadora nunca se completa só por ter sido feita.", "György Kepes", "Education of Vision"],
  ["O pintor se esforça por representar apenas o que se vê.", "Leon Battista Alberti", "Da pintura"],
  ["Sem experimentação não há descoberta, e sem descoberta não há renovação.", "László Moholy-Nagy", "Vision in Motion"],
  ["Quem busca a perfeição em tudo não a alcança em nada.", "Eugène Delacroix", "Diário, 1858"],
  ["Ver uma coisa é estar em contato com ela.", "James J. Gibson", "Em The Visual Arts Today"],
  ["O objetivo da Arte é criar uma realidade da mesma intensidade, e não reproduzir a realidade.", "Alberto Giacometti", ""],
  ["Dê valor não ao que você criou, mas ao que aprendeu.", "Vernon Blake", "The Art and Craft of Drawing"],
  ["Tocamos as coisas para ter certeza da realidade.", "Anni Albers", ""],
  ["Sinto um desejo ardente de ser grande na simplicidade.", "Paula Modersohn-Becker", "Diário, 1903"],
  ["Aos setenta e três, comecei a entender a verdadeira construção dos animais e das plantas.", "Katsushika Hokusai", "Cem vistas do monte Fuji, 1834"],
  ["É preciso refazer o mesmo tema dez vezes, cem vezes.", "Edgar Degas", ""],
  ["Cada material tem uma natureza própria.", "Ruth Asawa", ""],
  ["O desenhista vê desenhos na natureza; o pintor, pinturas.", "Max J. Friedländer", "On Art and Connoisseurship, 1942"],
  ["Não quero ter razão na teoria, mas diante da natureza.", "Paul Cézanne", "Carta a Émile Bernard, 1904"],
  ["O que seria a vida se não ousássemos pôr mãos à obra?", "Vincent van Gogh", "Carta a Theo, 1881"],
  ["Temos que voltar ao próprio material, ao seu estado original.", "Anni Albers", "Work with Material, 1937"],
];
const FRASE_SAL = "14";
function fraseDoDia(id, d = new Date()){
  let h = 2166136261;
  for(const c of FRASE_SAL + id) h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
  const dia = Math.round(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 864e5);
  const [texto, autor, fonte] = FRASES[(dia + h % FRASES.length) % FRASES.length];
  return { texto, autor, fonte };
}
