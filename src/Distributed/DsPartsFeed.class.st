"
I am one side of a join that comes from files.
"
Class {
	#name : 'DsPartsFeed',
	#superclass : 'Object',
	#instVars : [
		'parts'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsPartsFeed class >> parts: aCollection [

	^ self new
		  setParts: aCollection;
		  yourself
]

{ #category : 'enumerating' }
DsPartsFeed >> do: aBlock in: aRun [
	"Give each pair to the block."

	aRun chunksOf: parts do: [ :records | records do: aBlock ]
]

{ #category : 'initialization' }
DsPartsFeed >> setParts: aCollection [

	parts := aCollection
]
