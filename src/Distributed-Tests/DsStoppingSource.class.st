"
I am the beginning of a plan. I end the process that asks me about my cut. DsCollection>>#saved asks that when all the files are there and nobody has the new collection yet.

	source := DsStoppingSource label: 'a list' pieces: collection node pieces.
	(DsCollection pool: pool node: source) saved. ""the active process has ended""

"
Class {
	#name : 'DsStoppingSource',
	#superclass : 'DsSource',
	#category : 'Distributed-Tests-Processes',
	#package : 'Distributed-Tests',
	#tag : 'Processes'
}

{ #category : 'partitions' }
DsStoppingSource >> hasCurrentCut [

	Processor activeProcess terminate.
	^ super hasCurrentCut
]
