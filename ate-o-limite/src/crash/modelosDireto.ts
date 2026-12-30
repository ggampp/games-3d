/** Carrega os modelos junto com o código: para os testes e a garagem de provas, que não têm tela de espera. */
import arquivo from './modelos.json';
import { usaModelos } from './forma.ts';
usaModelos(arquivo);
