"
I evaluate code as a Playground does, without a window: a variable that the code does not declare is made when it is needed.

	DsTestPlayground new evaluate: 'factor := 2. [ :each | each * factor ]'

"
Class {
	#name : 'DsTestPlayground',
	#superclass : 'Object',
	#instVars : [
		'bindings'
	],
	#category : 'Distributed-Tests-Core',
	#package : 'Distributed-Tests',
	#tag : 'Core'
}

{ #category : 'compiler' }
DsTestPlayground >> bindingOf: aString [

	^ bindings at: aString asSymbol ifAbsentPut: [ WorkspaceVariable key: aString asSymbol ]
]

{ #category : 'compiler' }
DsTestPlayground >> canAddBindingOf: aString [

	^ aString first isLowercase
]

{ #category : 'evaluating' }
DsTestPlayground >> evaluate: aString [

	^ self class compiler
		  requestor: self;
		  evaluate: aString
]

{ #category : 'compiler' }
DsTestPlayground >> hasBindingOf: aString [

	^ bindings includesKey: aString asSymbol
]

{ #category : 'initialization' }
DsTestPlayground >> initialize [

	super initialize.
	bindings := Dictionary new
]

{ #category : 'compiler' }
DsTestPlayground >> interactive [

	^ false
]

{ #category : 'compiler' }
DsTestPlayground >> needRequestorScope [
	"I know variables that nobody declared."

	^ true
]

{ #category : 'compiler' }
DsTestPlayground >> notify: aString at: anInteger in: aStream [

	self error: aString
]
